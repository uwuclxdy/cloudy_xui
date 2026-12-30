// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a secret field shows: a row of dots, each of which opens into its letter
// and shuts again, and the eye that does it. The dots tell how many signs there
// are and nothing else: of a hidden word not even the width is known here.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
part of 'input.dart';

const String _dot = '\u2022';

double _soft(double at) => Curves.easeOutQuad.transform(clampDouble(at, 0, 1));
double _even(double at) => Curves.easeInOut.transform(clampDouble(at, 0, 1));
double _mix(double from, double to, double at) => from + (to - from) * at;
Duration get _now => SchedulerBinding.instance.currentFrameTimeStamp;

// How the field sets its hidden words: a dot every 0.7 of their size, on whole
// pixels. The font's own dot, which takes 0.34, is not seen.
TextStyle _hides(BuildContext context, TextStyle style) {
  final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
  final pixels = MediaQuery.devicePixelRatioOf(context);
  final space = (size * 0.7 * pixels).round() / pixels - size * 0.34;
  return style.copyWith(color: const Color(0x00000000), letterSpacing: space);
}

// The text field [child] holds the caret, the selection and the scroll; this
// draws its words while they are dots and on the way there and back.
class _SecretWords extends SingleChildRenderObjectWidget {
  const _SecretWords(this.field, this.ink, {required super.child});

  final _CloudyInputState field;
  final Color ink;

  @override
  _RenderSecret createRenderObject(BuildContext context) =>
      _RenderSecret(field, ink);

  @override
  void updateRenderObject(BuildContext context, _RenderSecret renderObject) =>
      renderObject.take(ink);
}

// A sign that has just come, or one that goes.
class _Beat {
  _Beat(this.at, {required this.goes});

  final int at;
  final bool goes;
  final Duration _since = _now;

  double get way => _soft((_now - _since).inMicroseconds / 140000);
  double get share => goes ? 0.8 - 0.8 * way : 0.4 + 0.6 * way;
}

class _RenderSecret extends RenderProxyBox {
  _RenderSecret(this._field, this._ink) {
    _field._open.addListener(markNeedsPaint);
    _field._scroll.beyond = _beyond;
  }

  final _CloudyInputState _field;
  Color _ink;
  late bool _shown = _field._revealed;

  // Whether they were turned round and not laid out since, how far the side
  // that leaves is scrolled, and where the other one goes back to.
  bool _flips = false;
  double _left = 0;
  double? _back;

  void take(Color ink) {
    _ink = ink;
    markNeedsLayout();
    if (_shown == _field._revealed) return;
    _shown = !_shown;
    _back = _way == (_shown ? 0 : 1) ? null : _left;
    _left = _scrolled;
    _flips = true;
  }

  double get _way => _field._open.value;
  double get _scrolled =>
      _field._scroll.hasClients ? _field._scroll.position.pixels : 0;

  @override
  void dispose() {
    _field._open.removeListener(markNeedsPaint);
    _field._scroll.beyond = null;
    for (final letter in _letters) {
      letter?.dispose();
    }
    super.dispose();
  }

  // Whether they are on the way. Only then the words are known: where the caret
  // stands before each sign and after the last one, among the dots and among
  // the words, and the letters as they are drawn, null for one that is a dot.
  bool _turns = false;
  List<double> _dots = const [0];
  List<double> _words = const [0];
  List<TextPainter?> _letters = const [];
  final List<_Beat> _beats = [];
  String? _text;

  // The letter that was still to be seen as they set out: it stays a letter.
  int _kept = -1;
  double _middle = 0;
  double _em = 0;

  // Under reduced motion the two fade one after the other, and so do letters
  // that are joined or read from the right: they are no row of single ones.
  static final _joined = RegExp(r'[\u0590-\u109F\u1780-\u18AF\uFB1D-\uFEFC]');
  bool get _still => cloudyReduceMotion(_field.context);
  bool _fades = false;

  TextSelection get _chosen {
    final chosen = _field._controller.selection;
    return chosen.isValid ? chosen : const TextSelection.collapsed(offset: 0);
  }

  // The frames of a move only paint: all of it is set here.
  void _set(RenderEditable field) {
    final style = field.text!.style!.copyWith(color: _ink, letterSpacing: 0);
    final wide = math.max<double>(0, size.width - field.cursorWidth - 1);
    TextPainter line(String text, TextStyle style, [double least = 0]) =>
        TextPainter(
          text: TextSpan(text: text, style: style),
          textAlign: field.textAlign,
          textDirection: field.textDirection,
          textScaler: field.textScaler,
          strutStyle: field.strutStyle,
        )..layout(minWidth: least);
    List<double> stops(String text, TextStyle style, [double before = 0]) {
      final set = line(text, style, wide);
      _em = set.textScaler.scale(style.fontSize!);
      final foot = set.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      _middle = foot - _em * 0.527 / 2;
      double at(int at) =>
          set.getOffsetForCaret(TextPosition(offset: at), Rect.zero).dx;
      final all = TextSelection(baseOffset: 0, extentOffset: text.length);
      final end = set.getBoxesForSelection(all).lastOrNull;
      final stops = [
        for (var i = 0; i < text.length; i++) at(i) - before,
        if (end == null) at(0) else end.right - before,
      ];
      set.dispose();
      return stops;
    }

    _turns = _field._open.moving || _way != (_shown ? 1 : 0);
    final (was, words) = (_text, _field._controller.text);
    final now = _shown ? _dot * words.length : field.plainText;
    _text = _shown && !_turns ? null : now;
    // The font sets half of the space before a sign. A dot begins where a
    // letter does.
    final hidden = _hides(_field.context, style);
    _dots = stops(now, hidden, hidden.letterSpacing! / 2 + 1);
    _words = _turns ? stops(words, style) : _dots;
    for (final letter in _letters) {
      letter?.dispose();
    }
    // A phone shows the letter last typed for a moment.
    _fades = _turns && (_still || _joined.hasMatch(words));
    final signs = _fades ? [words] : (_turns ? words : now).characters;
    final least = _fades ? wide : 0.0;
    _letters = [
      for (final sign in signs)
        if (sign == _dot && !_turns) null else line(sign, style, least),
    ];
    final last = was?.indexOf(RegExp('[^$_dot]')) ?? -1;
    if (_flips && _back == null) _kept = last;
    if (was == null || _shown || _still) return;
    // What was typed or taken away stands at the caret. Where the two differ
    // would tell which letters are the same.
    final more = now.length - was.length;
    final caret = _field._controller.selection.end;
    final from = (caret < 0 ? now.length : caret) - math.max<int>(0, more);
    for (var i = 0; i < more.abs(); i++) {
      _beats.add(_Beat(from + i, goes: more < 0));
    }
    if (last < 0 || last >= now.length || now[last] != _dot) return;
    _beats.add(_Beat(last, goes: false));
  }

  @override
  void performLayout() {
    super.performLayout();
    final field = cloudyEditableIn(child)!;
    _set(field);
    if (!_flips) return;
    _flips = false;
    if (!_field._scroll.hasClients) return;
    // Hidden at once they lie where the caret is in sight: where the words
    // were scrolled to would tell how wide the letters are.
    if (!_turns) {
      final caret = _dots[_chosen.extentOffset];
      return _scrollTo(field, caret + field.cursorWidth + 1 - size.width);
    }
    // The caret keeps its place, or the first letter in sight does.
    final (from, to) = _shown ? (_dots, _words) : (_words, _dots);
    var at = _chosen.extentOffset;
    if (from[at] < _left || from[at] > _left + size.width) {
      at = math.max(0, from.indexWhere((x) => x >= _left));
    }
    _scrollTo(field, _back ?? _left + to[at] - from[at]);
  }

  void _scrollTo(RenderEditable field, double to) {
    final position = _field._scroll.position;
    final (least, most) = (position.minScrollExtent, position.maxScrollExtent);
    position
      ..correctBy(clampDouble(to, least, most) - position.pixels)
      ..applyContentDimensions(least, most);
    field.markNeedsPaint();
  }

  double _dotAt(int at) => _dots[at] - (_shown ? _left : _scrolled);
  double _wordAt(int at) =>
      _words[at] - (_shown || !_turns ? _scrolled : _left);

  // What the edges hold back goes over from the one side to the other.
  (double, double)? _beyond() {
    if (!_turns) return null;
    final last = _dots.length - 1;
    final to = _mix(_dotAt(last), _wordAt(last), _way) + 3 - size.width;
    return (math.max(0, -_mix(_dotAt(0), _wordAt(0), _way)), math.max(0, to));
  }

  // How far the dot [at] is open: those to the left are a little ahead.
  double _open(int at) {
    if (!_turns || _fades) return _way.roundToDouble();
    final wide = math.min(size.width, _dots.last - _dots.first);
    final place = (_dotAt(at) - _dots.first) / math.max(wide, 5 * _em);
    return _even(_way * 1.45 - 0.4 * clampDouble(place, 0, 1));
  }

  // Where the caret at [at] stands on the way, going with the sign [by].
  double _caretAt(int at, int by) =>
      _mix(_dotAt(at), _wordAt(at), _open(math.max(0, by)));

  // The field sets its own caret to the right of where the dots leave room for
  // one: how far, as last painted.
  double _aside = 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(-_aside, 0, 0, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    final field = cloudyEditableIn(child)!;
    final chosen = _chosen;
    final own = field.getLocalRectForCaret(TextPosition(offset: chosen.start));
    final goal = (_shown ? _wordAt : _dotAt)(chosen.start);
    _aside = _shown ? 0 : own.left - goal;
    if (_shown && !_turns) return super.paint(context, offset);
    // On the way the field's own picture is at the end of it already.
    final at = offset - Offset(_aside, 0);
    _turns ? context.pushOpacity(at, 0, super.paint) : super.paint(context, at);
    final canvas = context.canvas
      ..save()
      ..clipRect((offset & size).inflate(2))
      ..translate(offset.dx, offset.dy);
    final to = _caretAt(chosen.end, chosen.end - 1);
    final from = chosen.isCollapsed ? to : _caretAt(chosen.start, chosen.start);
    final ink = Paint()..color = field.selectionColor ?? _ink;
    if (_turns) {
      // What hangs from the two ends of a selection goes with them.
      void hangs(LeaderLayer? end, double x) => end?.offset = Offset(
        clampDouble(x, 0, size.width) + _aside,
        end.offset.dy,
      );
      hangs(field.startHandleLayerLink.leader, from);
      hangs(field.endHandleLayerLink.leader, to);
      canvas.drawRect(Rect.fromLTRB(from, own.top, to, size.height), ink);
    }
    _paintWords(canvas);
    if (_turns && chosen.isCollapsed && field.hasFocus && _field._hasCaret) {
      final radius = field.cursorRadius ?? Radius.zero;
      final caret = own.shift(Offset(to - goal - _aside, 0));
      ink.color = field.cursorColor!.withValues(alpha: 1);
      canvas.drawRRect(RRect.fromRectAndRadius(caret, radius), ink);
    }
    canvas.restore();
  }

  void _paintWords(Canvas canvas) {
    final paint = Paint()..color = _ink;
    void dot(double x, double grown) =>
        canvas.drawCircle(Offset(x, _middle), _em * 0.2 * grown, paint);
    // A dot is its letter, small and so bold that it has run together.
    void letter(TextPainter ink, double x, double open) {
      final size = _mix(0.1, 1, open);
      final bold = _em * 0.08 * (1 - _soft(open / 0.7)) / size;
      canvas
        ..save()
        ..translate(x, _middle)
        ..scale(size);
      for (var i = bold == 0 ? 0 : 8; i >= 0; i--) {
        final by = Offset.fromDirection(i * math.pi / 4, i == 0 ? 0 : bold);
        ink.paint(canvas, by - Offset(ink.width / 2, _middle));
      }
      canvas.restore();
    }

    final seen = Color.fromRGBO(0, 0, 0, (2 * _way - 1).abs());
    if (_fades) canvas.saveLayer(null, Paint()..color = seen);
    var next = 0;
    for (final ink in _letters) {
      final from = next;
      next += ink?.plainText.length ?? 1;
      final open = ink == null || _turns ? _open(from) : 1.0;
      final middle = (_dotAt(from) + _dotAt(next)) / 2;
      // A whole line is set from the field's own edge.
      final edge = _fades ? _words[0] : 0;
      final home = _turns ? _wordAt(from) - edge + ink!.width / 2 : middle;
      final looks = _turns && !_fades && from == _kept ? 1.0 : open;
      var grown = 1.0;
      for (var at = from; at < next; at++) {
        final come = _beats.where((beat) => beat.at == at && !beat.goes);
        if (come.isNotEmpty) grown = come.last.share;
        final spot = (_dotAt(at) + _dotAt(at + 1)) / 2;
        dot(_mix(spot, home, open), grown * (1 - _soft((looks - 0.2) / 0.45)));
      }
      if (ink == null || looks == 0) continue;
      letter(ink, _mix(middle, home, open), looks * (_turns ? 1 : grown));
    }
    if (_fades) canvas.restore();
    for (final beat in _beats.where((beat) => beat.goes)) {
      final last = math.min(beat.at, next);
      dot(_dotAt(last) + (beat.at - last + 0.5) * _em * 0.7, beat.share);
    }
    _beats.removeWhere((beat) => beat.way == 1);
    if (_beats.isEmpty) return;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      if (attached) markNeedsPaint();
    });
  }
}

// The eye at a secret field's end, in the stroke and the box of the icon set.
// Shut it has its lashes and stands a little higher, to have them in the box.
class _EyePainter extends CustomPainter {
  _EyePainter(this.open, this.ink, {required this.still})
    : super(repaint: open);

  final CloudyGlide open;
  final Color ink;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final way = open.value;
    final lift = still ? way.roundToDouble() : _even(way * 1.05);
    final seen = Color.fromRGBO(0, 0, 0, still ? (2 * way - 1).abs() : 1);
    final corner = _mix(4.8, 8, lift);
    final over = corner + _mix(6, -6, lift);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyIconStrokeWidth(16)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    canvas
      ..saveLayer(null, Paint()..color = seen)
      ..scale(size.shortestSide / 16);
    final lash = 2.3 * (1 - _soft(lift / 0.5));
    for (final (x, y) in const [(-5, 2.3), (-1.8, 4.3), (1.8, 4.3), (5, 2.3)]) {
      final (root, out) = (Offset(8.0 + x, corner + y), Offset(x + 0.0, y + 2));
      canvas.drawLine(root, root + out / out.distance * lash, stroke);
    }
    final lids = Path()
      ..moveTo(14.6, corner)
      ..cubicTo(11.6, corner + 6, 4.4, corner + 6, 1.4, corner)
      ..cubicTo(4.4, over, 11.6, over, 14.6, corner);
    canvas.drawPath(lids, stroke);
    // The pupil is there from the first, and the lid lifts off it.
    if (lift > 0) canvas.clipPath(lids);
    if (lift > 0) canvas.drawCircle(Offset(8, corner), 2, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EyePainter old) => old.ink != ink || old.still != still;
}
