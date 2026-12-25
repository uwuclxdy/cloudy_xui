// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Finds what code is made of: the words of its language, its quoted text, its
// numbers and its comments, for the colours of a code block and of a change.
//
// It reads the text once from its start to its end and knows no grammar: where
// a sign can mean two things (a slash that divides or starts a pattern, an
// apostrophe in a word) it looks at what stands before it, and what it cannot
// tell stays plain. A language it does not know is plain as a whole.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/code_lines.dart'
    show CloudyCodeKind, CloudyCodeMark;

/// The coloured stretches of [code], first to last, for a `CloudyCodeBlock`'s
/// `marks` or for lines an app draws by itself. A `CloudyCodeBlock` and a
/// `CloudyDiffView` call it on their own.
///
/// The language is the one [language] names (`dart`, `ts`, `bash`), else the
/// one of [fileName]'s ending. It knows C and C++, Dart, Go, Java, JavaScript
/// and TypeScript, JSON, Kotlin, Python, Rust, shell, SQL, Swift, YAML, and
/// TOML with its older kin; for any other it returns no stretch.
List<CloudyCodeMark> cloudyCodeMarks(
  String code, {
  String? language,
  String? fileName,
}) {
  final way = _wayOf(language, fileName);
  if (way == null || code.isEmpty) return const [];
  final reader = _Reader(code, way);
  switch (way.shape) {
    case _Shape.yaml:
      reader.yaml();
    case _Shape.ini:
      reader.ini();
    case _:
      reader.code();
  }
  return reader.marks;
}

/// Whether [language] or the ending of [fileName] is one of those
/// [cloudyCodeMarks] knows. Internal.
bool cloudyKnowsCode(String? language, String? fileName) =>
    _wayOf(language, fileName) != null;

_Way? _wayOf(String? language, String? fileName) {
  if (_ways[language?.trim().toLowerCase()] case final way?) return way;
  if (fileName == null) return null;
  final name = fileName.substring(fileName.lastIndexOf('/') + 1).toLowerCase();
  final dot = name.lastIndexOf('.');
  // `.bashrc` is an ending and no name.
  return dot < 0 ? null : _ways[name.substring(dot + 1)];
}

/// What is read apart from the common rules.
enum _Shape {
  plain,
  dart,
  script,
  json,
  python,
  rust,
  c,
  shell,
  swift,
  sql,
  yaml,
  ini,
}

/// One way of quoting.
class _Quote {
  const _Quote(this.open, {this.escapes = true, this.lines = false, this.hole});

  /// What starts it and what ends it.
  final String open;

  /// Whether a backslash takes the next sign with it.
  final bool escapes;

  /// Whether it runs over the end of a line.
  final bool lines;

  /// What starts a piece of code inside it.
  final String? hole;
}

class _Way {
  _Way({
    String words = '',
    String values = 'true false null',
    this.shape = _Shape.plain,
    this.quotes = const [_Quote('"'), _Quote("'")],
    this.comments = const ['//'],
    this.blocks = true,
    this.nests = false,
    this.anyCase = false,
  }) : words = words.split(' ').toSet(),
       values = values.split(' ').toSet();

  final _Shape shape;

  /// The words of the language, and those that are a value.
  final Set<String> words;
  final Set<String> values;

  /// Longer ones first.
  final List<_Quote> quotes;

  /// What starts a comment that ends with its line.
  final List<String> comments;

  /// Whether `/*` starts one that ends with `*/`, and whether one may lie in
  /// another.
  final bool blocks;
  final bool nests;

  /// Whether a word counts however it is written.
  final bool anyCase;
}

final _Way _dart = _Way(
  shape: _Shape.dart,
  words:
      'abstract as assert async await break case catch class const continue '
      'covariant default do else enum export extends extension external '
      'factory final finally for if implements import in is late mixin new '
      'operator part required rethrow return sealed static super switch this '
      'throw try typedef var void while with yield',
  quotes: const [
    _Quote("'''", lines: true, hole: r'${'),
    _Quote('"""', lines: true, hole: r'${'),
    _Quote("'", hole: r'${'),
    _Quote('"', hole: r'${'),
  ],
  nests: true,
);

final _Way _script = _Way(
  shape: _Shape.script,
  words:
      'abstract as async await break case catch class const continue debugger '
      'declare default delete do else enum export extends finally for from '
      'function if implements import in instanceof interface keyof let '
      'namespace new of private protected public readonly return satisfies '
      'static super switch this throw try type typeof var void while yield',
  values: 'true false null undefined NaN Infinity',
  quotes: const [
    _Quote('`', lines: true, hole: r'${'),
    _Quote("'"),
    _Quote('"'),
  ],
);

final _Way _json = _Way(shape: _Shape.json, quotes: const [_Quote('"')]);

final _Way _python = _Way(
  shape: _Shape.python,
  words:
      'and as assert async await break class continue def del elif else '
      'except finally for from global if import in is lambda nonlocal not or '
      'pass raise return try while with yield',
  values: 'True False None',
  quotes: const [
    _Quote("'''", lines: true),
    _Quote('"""', lines: true),
    _Quote("'"),
    _Quote('"'),
  ],
  comments: const ['#'],
  blocks: false,
);

final _Way _go = _Way(
  words:
      'break case chan const continue default defer else fallthrough for func '
      'go goto if import interface map package range return select struct '
      'switch type var',
  values: 'true false nil iota',
  quotes: const [
    _Quote('`', escapes: false, lines: true),
    _Quote('"'),
    _Quote("'"),
  ],
);

final _Way _rust = _Way(
  shape: _Shape.rust,
  words:
      'as async await break const continue crate dyn else enum extern fn for '
      'if impl in let loop match mod move mut pub ref return self Self static '
      'struct super trait type unsafe use where while',
  values: 'true false',
  quotes: const [_Quote('"', lines: true)],
  nests: true,
);

final _Way _java = _Way(
  words:
      'abstract assert boolean break byte case catch char class continue '
      'default do double else enum extends final finally float for if '
      'implements import instanceof int interface long native new package '
      'private protected public return short static super switch synchronized '
      'this throw throws transient try var void volatile while',
  quotes: const [_Quote('"""', lines: true), _Quote('"'), _Quote("'")],
);

final _Way _kotlin = _Way(
  words:
      'abstract as break class companion const continue do else enum for fun '
      'if import in interface internal is lateinit object override package '
      'private protected public return sealed super suspend this throw try '
      'typealias val var when while',
  quotes: const [
    _Quote('"""', escapes: false, lines: true, hole: r'${'),
    _Quote('"', hole: r'${'),
    _Quote("'"),
  ],
  nests: true,
);

final _Way _swift = _Way(
  shape: _Shape.swift,
  words:
      'as async await break case catch class continue default defer deinit do '
      'else enum extension fileprivate final for func guard if import in init '
      'inout internal is lazy let mutating override private protocol public '
      'repeat return self Self static struct super switch throw throws try '
      'typealias var weak where while',
  values: 'true false nil',
  quotes: const [
    _Quote('"""', lines: true, hole: r'\('),
    _Quote('"', hole: r'\('),
  ],
  nests: true,
);

const String _cWords =
    'auto break case char const continue default do double else enum extern '
    'float for goto if inline int long return short signed sizeof static '
    'struct switch typedef union unsigned void volatile while';

final _Way _c = _Way(
  shape: _Shape.c,
  words: _cWords,
  values: 'true false NULL',
);

final _Way _cpp = _Way(
  shape: _Shape.c,
  words:
      '$_cWords bool catch class constexpr delete explicit namespace new '
      'noexcept operator private protected public template this throw try '
      'typename using virtual',
  values: 'true false nullptr NULL',
);

final _Way _shell = _Way(
  shape: _Shape.shell,
  words:
      'if then elif else fi for while until do done case esac in function '
      'select return export local readonly declare exit set unset source trap',
  values: '',
  quotes: const [
    _Quote("'", escapes: false, lines: true),
    _Quote('"', lines: true, hole: r'$('),
  ],
  comments: const ['#'],
  blocks: false,
);

final _Way _sql = _Way(
  shape: _Shape.sql,
  words:
      'add all alter and as asc begin between by cascade case check column '
      'commit constraint create cross default delete desc distinct drop else '
      'end except exists foreign from full group having if in index inner '
      'insert intersect into is join left like limit not offset on or order '
      'outer over partition primary references returning right rollback '
      'select set table then transaction union unique update using values '
      'view when where with',
  // A doubled quote inside one reads as two that touch: the same stretch.
  quotes: const [_Quote("'", escapes: false, lines: true)],
  comments: const ['--'],
  anyCase: true,
);

final _Way _yaml = _Way(shape: _Shape.yaml);
final _Way _ini = _Way(shape: _Shape.ini);

/// The names and the endings of each.
final Map<String, _Way> _ways = {
  for (final (names, way) in [
    ('dart', _dart),
    ('js javascript mjs cjs jsx ts typescript mts cts tsx', _script),
    ('json jsonc json5 arb', _json),
    ('py python pyi', _python),
    ('go golang', _go),
    ('rs rust', _rust),
    ('java', _java),
    ('kt kts kotlin', _kotlin),
    ('swift', _swift),
    ('c', _c),
    ('h cc cpp cxx c++ hh hpp', _cpp),
    ('sh bash zsh shell bashrc zshrc profile', _shell),
    ('sql', _sql),
    ('yaml yml', _yaml),
    (
      'toml ini cfg env properties editorconfig desktop service timer socket',
      _ini,
    ),
  ])
    for (final name in names.split(' ')) name: way,
};

const int _lf = 0x0A;
const int _space = 0x20;
const int _hash = 0x23;
const int _single = 0x27;
const int _double = 0x22;
const int _slash = 0x2F;
const int _star = 0x2A;
const int _back = 0x5C;
const int _less = 0x3C;
const int _more = 0x3E;
const int _curly = 0x7B;
const int _curlyEnd = 0x7D;
const int _paren = 0x28;
const int _parenEnd = 0x29;
const int _square = 0x5B;
const int _squareEnd = 0x5D;
const int _colon = 0x3A;
const int _dot = 0x2E;
const int _comma = 0x2C;
const int _equals = 0x3D;
const int _dash = 0x2D;
const int _dollar = 0x24;

bool _digit(int c) => c >= 0x30 && c <= 0x39;

// A sign of another script counts as a letter: a name may hold it.
bool _letter(int c) =>
    c >= 0x61 && c <= 0x7A || c >= 0x41 && c <= 0x5A || c == 0x5F || c > 0x7F;

bool _inName(int c) => _letter(c) || _digit(c) || c == _dollar;

bool _blank(int c) => c == _space || c == 0x09 || c == 0x0D;

class _Reader {
  _Reader(this.text, this.way);

  final String text;
  final _Way way;
  final List<CloudyCodeMark> marks = [];
  int at = 0;

  // The last sign that was no blank and no comment, 0 behind a word, and
  // whether what stands before [at] is a value: a slash behind one divides.
  int before = 0;
  bool value = false;

  // In a shell: whether a command starts here, whether a word of this line
  // waits for its `in`, and the words that end the texts its commands take
  // from the lines below.
  bool command = true;
  bool waits = false;
  List<(String, {bool tabs})> below = [];

  // How many pieces of code and how many elements lie in one another.
  int _deep = 0;
  static const int _deepest = 40;
  int _nested = 0;
  static const int _mostNested = 200;

  // How many signs were read in vain, for a quote or an element that was none.
  // One inside another doubles that with each, so past a few times the whole
  // text nothing is looked for inside them any more.
  int _vain = 0;
  bool get _gaveUp => _vain > 4 * text.length;

  int _look(int i) => i >= 0 && i < text.length ? text.codeUnitAt(i) : 0;

  int _held(int i) => i > text.length ? text.length : i;

  void _mark(int from, int to, CloudyCodeKind kind) {
    if (to > from) marks.add(CloudyCodeMark(from, to, kind));
  }

  int _lineEnd(int from) {
    final end = from < text.length ? text.indexOf('\n', from) : -1;
    return end < 0 ? text.length : end;
  }

  /// Where [sign] stands in the line of [from], from there on; -1 for nowhere.
  int _inLine(int sign, int from) {
    for (var i = from; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c == sign) return i;
      if (c == _lf) return -1;
    }
    return -1;
  }

  /// The next place that is no blank and no end of a line.
  int _past(int from) {
    var i = from;
    while (_blank(_look(i)) || _look(i) == _lf) {
      i++;
    }
    return i;
  }

  bool _isValue() {
    before = 0;
    command = false;
    return value = true;
  }

  /// Reads on until [closes], the sign that ends the piece of code it is in,
  /// or to the end; with [inLine] to the end of the line at the most.
  void code({int opens = 0, int closes = 0, bool inLine = false}) {
    var inside = 0;
    while (at < text.length) {
      final c = text.codeUnitAt(at);
      if (c == _lf) {
        if (inLine) return;
        at++;
        command = true;
        waits = false;
        if (below.isNotEmpty) _readBelow();
      } else if (_blank(c)) {
        at++;
      } else if (_letter(c) || c == _dollar && way.shape != _Shape.shell) {
        _word();
      } else if (_digit(c)) {
        _number();
      } else {
        if (closes != 0) {
          if (c == opens) inside++;
          if (c == closes && inside-- == 0) return;
        }
        if (_comment(c) || _special(c) || _quoted(c)) continue;
        at++;
        before = c;
        value = c == _parenEnd || c == _squareEnd || c == _curlyEnd;
        // `;`, `|`, `&`, a bracket and a backtick are followed by a command.
        command =
            c == 0x3B ||
            c == 0x7C ||
            c == 0x26 ||
            c == 0x21 ||
            c == 0x60 ||
            c == _paren ||
            c == _parenEnd ||
            c == _curly;
      }
    }
  }

  bool _comment(int c) {
    if (c == _slash && way.blocks && _look(at + 1) == _star) {
      final from = at;
      at += 2;
      for (var deep = 1; at < text.length && deep > 0; at++) {
        final c = text.codeUnitAt(at);
        final next = _look(at + 1);
        if (c == _star && next == _slash) {
          deep--;
          at++;
        } else if (way.nests && c == _slash && next == _star) {
          deep++;
          at++;
        }
      }
      at = _held(at);
      _mark(from, at, CloudyCodeKind.comment);
      return true;
    }
    for (final sign in way.comments) {
      if (!text.startsWith(sign, at)) continue;
      // In a shell it starts a word: `$#` and `a#b` hold none.
      if (way.shape == _Shape.shell && at > 0) {
        final last = text.codeUnitAt(at - 1);
        if (!_blank(last) && last != _lf && !';()'.contains(text[at - 1])) {
          return false;
        }
      }
      final end = _lineEnd(at);
      _mark(at, end, CloudyCodeKind.comment);
      at = end;
      return true;
    }
    return false;
  }

  /// What only one language has.
  bool _special(int c) {
    switch (way.shape) {
      case _Shape.script:
        if (c == _slash) return !value && _pattern();
        if (c == _less) return !value && _element();
        // The apostrophe of a word on a page: no quote stands at a name's heel.
        if (c == _single && value && _letter(_look(at - 1))) {
          at++;
          return true;
        }
      case _Shape.rust when c == _single:
        final end = _look(at + 1) == _back
            ? _inLine(_single, at + 3)
            : _look(at + 2) == _single
            ? at + 2
            // One sign of two units.
            : _look(at + 3) == _single && _look(at + 1) >= 0xD800
            ? at + 3
            : -1;
        if (end >= 0) return _taken(at, end + 1);
        // It names how long something lives.
        at++;
        while (_inName(_look(at))) {
          at++;
        }
        return true;
      case _Shape.c when c == _hash:
        return _order();
      case _Shape.swift when c == _hash && _look(at + 1) == _double:
        return _until(at, at + 2, '"#');
      case _Shape.sql when c == _double || c == 0x60:
        // A quoted name, whatever word it is.
        final end = _inLine(c, at + 1);
        at = end < 0 ? at + 1 : end + 1;
        return true;
      case _Shape.shell when c == _back:
        at += 2;
        command = false;
        return true;
      case _Shape.shell when c == _less && _look(at + 1) == _less:
        return _hearsBelow();
      case _Shape.shell when c == _dollar && _look(at + 1) != _paren:
        return _variable();
      case _:
    }
    return false;
  }

  bool _taken(int from, int to) {
    at = _held(to);
    _mark(from, at, CloudyCodeKind.string);
    return _isValue();
  }

  /// Takes everything from [from] to the first [end] behind [inside].
  bool _until(int from, int inside, String end) {
    final to = text.indexOf(end, _held(inside));
    return _taken(from, to < 0 ? text.length : to + end.length);
  }

  /// `#include <map>`, the first thing of its line.
  bool _order() {
    var i = at - 1;
    while (_blank(_look(i))) {
      i--;
    }
    if (i >= 0 && _look(i) != _lf) return false;
    final from = at++;
    while (_blank(_look(at))) {
      at++;
    }
    final word = at;
    while (_letter(_look(at))) {
      at++;
    }
    _mark(from, at, CloudyCodeKind.keyword);
    if (!text.startsWith('include', word)) return true;
    while (_blank(_look(at))) {
      at++;
    }
    final end = _look(at) == _less ? _inLine(_more, at) : -1;
    return end < 0 || _taken(at, end + 1);
  }

  /// `$1`, `$name`, `${name:-other}`, `$'signs'`.
  bool _variable() {
    final next = _look(at + 1);
    if (next == _single) {
      return _string(at, at + 1, const _Quote("'", lines: true));
    }
    at++;
    if (next == _curly) {
      _skipBraces();
    } else if (_letter(next)) {
      while (_letter(_look(at)) || _digit(_look(at))) {
        at++;
      }
    } else {
      at++;
    }
    command = false;
    return true;
  }

  void _skipBraces() {
    var deep = 0;
    while (at < text.length) {
      final c = text.codeUnitAt(at++);
      if (c == _curly) deep++;
      if (c == _curlyEnd && --deep == 0) return;
      if (c == _back) at++;
    }
    at = _held(at);
  }

  bool _quoted(int c) {
    if (c != _single && c != _double && c != 0x60) return false;
    for (final quote in way.quotes) {
      if (text.startsWith(quote.open, at)) return _string(at, at, quote);
    }
    return false;
  }

  /// Takes what [quote] holds from [quoteAt] on, with what stands before it
  /// from [from]. A quote that nothing ends in its line is none, but for one
  /// at the end of the text: that one is still being written.
  bool _string(int from, int quoteAt, _Quote quote) {
    final open = quote.open;
    final end = open.codeUnitAt(0);
    final hole = _deep < _deepest && !_gaveUp ? quote.hole : null;
    final holeSign = hole?.codeUnitAt(0) ?? 0;
    final marked = marks.length;
    var start = from;
    at = quoteAt + open.length;
    while (at < text.length) {
      final c = text.codeUnitAt(at);
      if (c == holeSign && text.startsWith(hole!, at)) {
        // `{{` is a brace and no hole.
        if (hole.length == 1 && _look(at + 1) == c) {
          at += 2;
          continue;
        }
        _mark(start, at, CloudyCodeKind.string);
        at += hole.length;
        value = false;
        command = true;
        final opens = hole.codeUnitAt(hole.length - 1);
        final closes = opens == _paren ? _parenEnd : _curlyEnd;
        _deep++;
        code(opens: opens, closes: closes, inLine: !quote.lines);
        _deep--;
        if (_look(at) == closes) at++;
        start = at;
      } else if (c == _back && quote.escapes) {
        at += 2;
      } else if (c == _dollar &&
          way.shape == _Shape.shell &&
          _look(at + 1) == _curly) {
        at++;
        _skipBraces();
      } else if (c == end && text.startsWith(open, at)) {
        at += open.length;
        // In JSON a name is quoted too.
        _mark(
          start,
          at,
          way.shape == _Shape.json && _look(_past(at)) == _colon
              ? CloudyCodeKind.keyword
              : CloudyCodeKind.string,
        );
        return _isValue();
      } else if (c == _lf && !quote.lines) {
        marks.length = marked;
        _vain += at - quoteAt;
        at = quoteAt + open.length;
        value = false;
        return true;
      } else {
        at++;
      }
    }
    return _taken(start, text.length);
  }

  void _number() {
    final from = at;
    while (at < text.length) {
      final c = text.codeUnitAt(at);
      final next = _look(at + 1);
      if (_digit(c) || _letter(c)) {
        at++;
        // `1e-5`, never `0xE-5`.
        if ((c == 0x65 || c == 0x45) &&
            (next == _dash || next == 0x2B) &&
            _digit(_look(at + 1)) &&
            _look(from + 1) != 0x78) {
          at++;
        }
      } else if (c == _dot && _digit(next) ||
          c == _single &&
              way.shape == _Shape.c &&
              (_digit(next) || _letter(next))) {
        at++;
      } else {
        break;
      }
    }
    // In a command `web-2` and `10m` are names; a number is one by itself.
    if (way.shape != _Shape.shell || _alone(from, at)) {
      _mark(from, at, CloudyCodeKind.number);
    }
    _isValue();
  }

  bool _alone(int from, int to) {
    bool parts(int i) =>
        i < 0 || i >= text.length || ' \t\n=;()'.contains(text[i]);
    for (var i = from; i < to; i++) {
      final c = text.codeUnitAt(i);
      if (!_digit(c) && c != _dot) return false;
    }
    return parts(from - 1) && parts(to);
  }

  void _word() {
    final from = at++;
    while (_inName(_look(at))) {
      at++;
    }
    if (at - from <= 3 && _prefixed(from, _look(at))) return;
    var word = text.substring(from, at);
    if (way.anyCase) word = word.toLowerCase();
    // `...rest`, `0..n`: no dot of a name.
    final after = before == _dot && _look(from - 2) == _dot ? 0 : before;
    final leads = command;
    before = 0;
    command = false;
    value = true;
    if (way.values.contains(word)) {
      if (after != _dot && !_names(after)) {
        _mark(from, at, CloudyCodeKind.number);
      }
      return;
    }
    if (!way.words.contains(word)) return;
    if (!(way.shape == _Shape.shell
        ? _leadsShell(word, leads: leads)
        : _means(word, after))) {
      return;
    }
    _mark(from, at, CloudyCodeKind.keyword);
    value = word == 'this' || word == 'super' || word == 'self';
  }

  /// Whether a colon makes the word before it a name: `{ null: 1 }`, and never
  /// `wide ? null : 1`.
  bool _names(int after) =>
      way.shape == _Shape.script &&
      (after == _curly || after == _comma) &&
      _look(_past(at)) == _colon;

  /// Whether [word] is one of the language where it stands, behind the sign
  /// [after]: many are names in another place.
  bool _means(String word, int after) {
    // `promise.catch`; Rust alone has a word there.
    if (after == _dot) return word == 'await' && way.shape == _Shape.rust;
    final next = _past(at);
    final sign = _look(next);
    final apart = next > at;
    switch (way.shape) {
      case _Shape.script:
        return switch (word) {
          'from' => sign == _single || sign == _double,
          'of' =>
            apart &&
                sign != _equals &&
                (after == 0 || after == _squareEnd || after == _curlyEnd),
          'type' ||
          'namespace' ||
          'declare' => apart && (_letter(sign) || sign == _curly),
          'as' ||
          'satisfies' ||
          'keyof' => apart && !'=,:;)'.contains(String.fromCharCode(sign)),
          'default' || 'this' || 'super' => true,
          // `{ delete: 1 }`
          _ => sign != _colon,
        };
      case _Shape.dart:
        // A named argument; `part` is a word before a file alone.
        return switch (word) {
          'default' || 'this' || 'super' => true,
          'part' => sign == _single || sign == _double || _look(next) == 0x6F,
          _ => sign != _colon,
        };
      case _Shape.swift when after == _paren || after == _comma:
        // `insert(row, in: list)`, `value(for key: Key)`
        return sign != _colon &&
            const {
              'await', 'inout', 'let', 'self', 'super', 'try', 'var', //
            }.contains(word);
      case _Shape.rust:
        // `r#type` is a name.
        return after != _hash;
      case _:
        return true;
    }
  }

  bool _leadsShell(String word, {required bool leads}) {
    // `for name in`, `case word in`
    if (word == 'in') {
      final waited = waits;
      waits = false;
      return waited;
    }
    // `set=1` is a name.
    if (!leads || _look(at) == _equals) return false;
    if (word == 'for' || word == 'case' || word == 'select') waits = true;
    command = const {
      'if', 'then', 'elif', 'else', 'while', 'until', 'do', //
    }.contains(word);
    return true;
  }

  /// A quote with letters before it, from [from] to [at], where [next] stands:
  /// `r'raw'`, `f"{x}"`, `b"bytes"`.
  bool _prefixed(int from, int next) {
    final quotes = next == _single || next == _double;
    if (!quotes && (next != _hash || way.shape != _Shape.rust)) return false;
    final prefix = text.substring(from, at);
    final many = text.startsWith("'''", at) || text.startsWith('"""', at);
    final open = many ? text.substring(at, at + 3) : text[at];
    switch (way.shape) {
      case _Shape.dart when prefix == 'r':
        return _string(from, at, _Quote(open, escapes: false, lines: many));
      case _Shape.python:
        final letters = prefix.toLowerCase();
        if (!const {
          'r', 'b', 'f', 'u', 't', 'br', 'rb', 'fr', 'rf', 'tr', 'rt', //
        }.contains(letters)) {
          return false;
        }
        final holes = letters.contains('f') || letters.contains('t');
        return _string(
          from,
          at,
          _Quote(open, lines: many, hole: holes ? '{' : null),
        );
      case _Shape.rust when prefix == 'b' && next == _single:
        final end = _inLine(_single, _look(at + 1) == _back ? at + 3 : at + 2);
        return end >= 0 && _taken(from, end + 1);
      case _Shape.rust when prefix == 'b' || prefix == 'c':
        return next == _double &&
            _string(from, at, const _Quote('"', lines: true));
      case _Shape.rust when const {'r', 'br', 'cr'}.contains(prefix):
        var signs = 0;
        while (_look(at + signs) == _hash) {
          signs++;
        }
        return _look(at + signs) == _double &&
            _until(from, at + signs + 1, '"${'#' * signs}');
      case _Shape.c when prefix.endsWith('R') && next == _double:
        final inside = _inLine(_paren, at);
        return inside >= 0 &&
            _until(from, inside, ')${text.substring(at + 1, inside)}"');
      case _Shape.c when const {'L', 'u', 'U', 'u8'}.contains(prefix):
        return _string(from, at, _Quote(open));
      case _:
        return false;
    }
  }

  /// A pattern between two slashes, on one line.
  bool _pattern() {
    if (_gaveUp) return false;
    var i = at + 1;
    var set = false;
    for (; ; i++) {
      final c = _look(i);
      if (c == 0 || c == _lf) {
        _vain += i - at;
        return false;
      }
      if (c == _slash && !set) break;
      if (c == _back) i++;
      if (c == _square) set = true;
      if (c == _squareEnd) set = false;
    }
    i++;
    while (_letter(_look(i))) {
      i++;
    }
    return _taken(at, i);
  }

  /// An element written into the code: `<Row wide>words {code}</Row>`. False,
  /// with nothing read, where a `<` starts something else.
  bool _element() {
    if (_nested >= _mostNested || _gaveUp) return false;
    final from = at;
    final name = at + 1;
    var i = name;
    while (_inName(_look(i)) || _look(i) == _dot || _look(i) == _dash) {
      i++;
    }
    final after = _look(i);
    final ends = after == _more;
    if (!ends && (i == name || after != _slash && _past(i) == i)) return false;
    // `<T extends Row>(row) => row`, and a type before what it is asked of,
    // `<Row>row`: nothing closes it.
    if (text.startsWith('extends ', _past(i))) return false;
    if (ends && !_closes(text.substring(name, i))) return false;
    final marked = marks.length;
    _mark(name, i, CloudyCodeKind.keyword);
    at = i;
    while (true) {
      at = _past(at);
      final c = _look(at);
      if (c == 0) return _isValue();
      if (c == _slash && _look(at + 1) == _more) {
        at += 2;
        return _isValue();
      }
      if (c == _more) {
        at++;
        break;
      }
      if (c == _single || c == _double) {
        _until(at, at + 1, text[at]);
      } else if (c == _curly) {
        _inBraces();
      } else if (_letter(c) || c == _equals || c == _dash || c == _colon) {
        at++;
        while (_inName(_look(at)) || _look(at) == _dash) {
          at++;
        }
      } else {
        // No tag after all.
        marks.length = marked;
        _vain += at - from;
        at = from;
        return false;
      }
    }
    // What the element holds: words, code in braces, more elements.
    while (at < text.length) {
      final c = text.codeUnitAt(at);
      if (c == _curly) {
        _inBraces();
      } else if (c == _less && _look(at + 1) == _slash) {
        final end = _inLine(_more, at);
        final to = end < 0 ? _lineEnd(at) : end;
        _mark(at + 2, to, CloudyCodeKind.keyword);
        at = _held(to + 1);
        return _isValue();
      } else if (c == _less) {
        _nested++;
        final read = _element();
        _nested--;
        if (!read) at++;
      } else {
        at++;
      }
    }
    return _isValue();
  }

  // Where the last tag of each name closes: asked once for each name.
  final Map<String, int> _closing = {};

  bool _closes(String name) =>
      _closing.putIfAbsent(name, () => text.lastIndexOf('</$name')) > at;

  void _inBraces() {
    at++;
    value = false;
    _deep++;
    if (_deep > _deepest) {
      at--;
      _skipBraces();
    } else {
      code(opens: _curly, closes: _curlyEnd);
      at = _held(at + 1);
    }
    _deep--;
  }

  /// `<<END`: the lines below are a text, up to one that says END.
  bool _hearsBelow() {
    var i = at + 2;
    // `<<<` hands over a word.
    if (_look(i) == _less) {
      at = i + 1;
      return true;
    }
    final tabs = _look(i) == _dash;
    if (tabs) i++;
    final apart = _blank(_look(i));
    while (_blank(_look(i))) {
      i++;
    }
    final quote = _look(i);
    final quoted = quote == _single || quote == _double;
    if (quoted) i++;
    final from = i;
    while (_letter(_look(i)) || _digit(_look(i))) {
      i++;
    }
    final word = text.substring(from, i);
    // `1 << 4` and `a << b` count.
    if (word.isEmpty ||
        _digit(_look(from)) ||
        apart && !quoted && word != word.toUpperCase()) {
      at += 2;
      return true;
    }
    below.add((word, tabs: tabs));
    at = quoted ? i + 1 : i;
    return true;
  }

  void _readBelow() {
    for (final (word, :tabs) in below) {
      final from = at;
      var said = false;
      while (!said && at < text.length) {
        final end = _lineEnd(at);
        var line = text.substring(at, end).trimRight();
        if (tabs) line = line.replaceFirst(RegExp('^\t+'), '');
        said = line == word;
        if (said) _mark(from, at - 1, CloudyCodeKind.string);
        at = said ? end : _held(end + 1);
      }
      if (!said) _mark(from, at, CloudyCodeKind.string);
    }
    below = [];
  }

  /// Reads `name: value` line by line.
  void yaml() {
    while (at < text.length) {
      final start = at;
      final end = _lineEnd(start);
      while (_look(at) == _space) {
        at++;
      }
      var deep = at - start;
      while (_look(at) == _dash && _blank(_look(at + 1))) {
        deep = at - start;
        at += 2;
        while (_look(at) == _space) {
          at++;
        }
      }
      if (_colonOf(at, end) case final colon when colon >= 0) {
        deep = at - start;
        _mark(at, colon, CloudyCodeKind.keyword);
        at = colon + 1;
      }
      while (at < end && _blank(_look(at))) {
        at++;
      }
      final first = _look(at);
      if (first == 0x7C || first == _more) {
        final hash = _inLine(_hash, at);
        if (hash >= 0) _mark(hash, end, CloudyCodeKind.comment);
        _textBelow(end, deep);
      } else {
        _value(ini: false);
        at++;
      }
    }
  }

  /// Every line that stands further in than [deep] is a part of the text.
  void _textBelow(int end, int deep) {
    final from = at = _held(end + 1);
    var last = from;
    while (at < text.length) {
      final to = _lineEnd(at);
      var i = at;
      while (i < to && _blank(_look(i))) {
        i++;
      }
      if (i < to && i - at <= deep) break;
      if (i < to) last = to;
      at = _held(to + 1);
    }
    _mark(from, last, CloudyCodeKind.string);
  }

  /// Where the colon behind a name that starts at [from] stands; -1 for a line
  /// that starts with none.
  int _colonOf(int from, int end) {
    var i = from;
    final first = _look(i);
    if (first == _single || first == _double) {
      i = _inLine(first, i + 1) + 1;
      if (i == 0) return -1;
    } else if (from >= end || '{}[],&*!|>%@`#'.contains(text[from])) {
      return -1;
    }
    for (; i < end; i++) {
      final c = text.codeUnitAt(i);
      if (c == _hash && _blank(_look(i - 1))) return -1;
      if (c == _colon && (i + 1 == end || _blank(_look(i + 1)))) return i;
    }
    return -1;
  }

  /// Reads `[part]` and `name = value` line by line.
  void ini() {
    while (at < text.length) {
      at = _past(at);
      final c = _look(at);
      final end = _lineEnd(at);
      if (c == 0x3B || c == _hash) {
        _mark(at, end, CloudyCodeKind.comment);
        at = end;
        continue;
      }
      final equals = _inLine(_equals, at);
      if (c == _square && equals < 0) {
        var close = _inLine(_squareEnd, at);
        while (close >= 0 && _look(close + 1) == _squareEnd) {
          close++;
        }
        if (close >= 0) {
          _mark(at, close + 1, CloudyCodeKind.keyword);
          at = close + 1;
        }
      } else if (equals >= 0) {
        at = equals + 1;
      }
      _value(ini: true);
      at++;
    }
  }

  static final RegExp _one = RegExp(
    r'(?:[-+]?(?:0x[\da-fA-F]+|\d[\d_]*(?:\.\d+)?(?:[eE][-+]?\d+)?)'
    r'|true|false|null|yes|no|on|off|~)$',
  );

  /// Reads a value up to the end of its line, over it where a quote or a
  /// bracket runs on.
  void _value({required bool ini}) {
    // Whether a value may start here, and how many brackets are open.
    var fresh = true;
    var deep = 0;
    while (at < text.length) {
      final c = text.codeUnitAt(at);
      if (c == _lf && deep == 0) return;
      if (_blank(c) || c == _lf) {
        at++;
      } else if (c == _hash && (at == 0 || _past(at - 1) == at)) {
        final end = _lineEnd(at);
        _mark(at, end, CloudyCodeKind.comment);
        at = end;
      } else if (fresh && (c == _single || c == _double)) {
        final sign = text[at];
        final open = ini && text.startsWith(sign * 3, at) ? sign * 3 : sign;
        final from = at;
        at += open.length;
        while (at < text.length) {
          if (text.startsWith(open, at)) {
            // Two of them inside a line of YAML stand for one.
            if (ini || c == _double || _look(at + 1) != _single) break;
            at++;
          }
          at += c == _double && text.codeUnitAt(at) == _back ? 2 : 1;
        }
        at = _held(at + open.length);
        // In braces a name may be quoted.
        _mark(
          from,
          at,
          deep > 0 && _look(at) == _colon
              ? CloudyCodeKind.keyword
              : CloudyCodeKind.string,
        );
        fresh = false;
      } else if (fresh && (c == _square || c == _curly)) {
        at++;
        deep++;
      } else if (deep > 0 && (c == _squareEnd || c == _curlyEnd)) {
        at++;
        deep--;
        fresh = false;
      } else if (deep > 0 && (c == _comma || c == _colon || c == _equals)) {
        at++;
        fresh = true;
      } else {
        // All that stands up to the next sign, or to the end of the line.
        final from = at;
        while (at < text.length) {
          final c = text.codeUnitAt(at);
          final next = _look(at + 1);
          if (c == _lf || _blank(c) && next == _hash) break;
          if (deep > 0 &&
              (c == _comma ||
                  c == _squareEnd ||
                  c == _curlyEnd ||
                  c == _equals ||
                  c == _colon && _blank(next))) {
            break;
          }
          at++;
        }
        final word = text.substring(from, at).trimRight();
        if (deep > 0 && _look(at) == _colon) {
          _mark(from, at, CloudyCodeKind.keyword);
        } else if (fresh && _one.matchAsPrefix(word) != null) {
          _mark(from, from + word.length, CloudyCodeKind.number);
        }
        fresh = false;
      }
    }
  }
}
