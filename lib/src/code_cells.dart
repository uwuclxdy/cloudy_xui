// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The boxes of a code and the signs in them. A sign that is typed rises into
// its box and sinks out of it when it is taken back; one behind it that moves
// up goes along. Boxes and signs are painted by two render boxes over each
// other, so that the light of something at work runs through the signs alone,
// and a frame of any of it only paints. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/lights.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the boxes of a code stand in the width they are given.
@immutable
class CloudyCodeShape {
  /// The boxes of [groups] in [width], or as narrow as they like where that has
  /// no end, for signs read at [scaler].
  factory CloudyCodeShape(
    double width, {
    required List<int> groups,
    required TextScaler scaler,
  }) {
    final count = groups.fold(0, (sum, size) => sum + size);
    final gaps =
        (count - groups.length) * CloudySpace.cell +
        (groups.length - 1) * CloudySpace.cellGroup;
    final wide = width.isFinite
        ? ((width - gaps) / count).clamp(0.0, _widest)
        : CloudyControls.cell.width;
    final lefts = <double>[];
    var left = 0.0;
    for (final size in groups) {
      for (var i = 0; i < size; i++) {
        lefts.add(left);
        left += wide + CloudySpace.cell;
      }
      left += CloudySpace.cellGroup - CloudySpace.cell;
    }
    // As large as its box lets it stand out, and never cut by it.
    final plain = CloudyType.cell.fontSize!;
    final sign = math.min(
      scaler.scale((wide * _share).clamp(plain, CloudyType.figure.fontSize!)),
      math.max(1, (wide - 2) / _advance),
    );
    return CloudyCodeShape._(
      lefts,
      wide,
      math.max(
        CloudyControls.cell.height,
        sign * CloudyType.cell.height! + 2 * _signRoom,
      ),
      sign.toDouble(),
    );
  }

  const CloudyCodeShape._(this.lefts, this.wide, this.tall, this.sign);

  // The most a box gets in a wide place, the size of a sign beside its box, and
  // the width of one in the letters of code, as a share of its size.
  static const double _widest = 60;
  static const double _share = 0.42;
  static const double _advance = 0.6;

  // The room above and below a sign in its box, in px.
  static const double _signRoom = 8;

  /// Where each box begins.
  final List<double> lefts;

  /// How wide a box is.
  final double wide;

  /// How high it is.
  final double tall;

  /// The size its sign is written in.
  final double sign;

  /// The room of all of them.
  Size get size => Size(lefts.last + wide, tall);

  /// Box [i].
  Rect operator [](int i) => Rect.fromLTWH(lefts[i], 0, wide, tall);

  /// The middle of box [at], or of the way between two.
  double middle(double at) {
    final i = at.floor().clamp(0, lefts.length - 1);
    final next = math.min(i + 1, lefts.length - 1);
    return lefts[i] + (lefts[next] - lefts[i]) * (at - i) + wide / 2;
  }

  /// The box nearest to [dx].
  int nearest(double dx) {
    var near = 0;
    for (var i = 1; i < lefts.length; i++) {
      if (dx >= (lefts[i - 1] + wide + lefts[i]) / 2) near = i;
    }
    return near;
  }
}

/// One sign, on its way into its box, out of it, or along to another.
class CloudyCodeSign {
  CloudyCodeSign._(this.text, this._box, this._there);

  /// What it is.
  final String text;
  final CloudySpring _box;
  final CloudySpring _there;

  /// Whether another one takes its place: it leaves upwards then.
  bool _gives = false;

  /// The number of its box, on its way between two of them too.
  double get box => _box.value;

  /// How much of it is there.
  double get there => _there.value.clamp(0.0, 1.0);

  /// How far it stands under its place, or over it, as a share of the way.
  double get off => (1 - there) * (_gives ? -1 : 1);
}

/// The signs of a code, the box that is typed in and the caret, on one clock.
class CloudyCodeMoves extends ChangeNotifier {
  /// Moves nothing yet.
  CloudyCodeMoves(TickerProvider vsync) : _clock = CloudySpringClock(vsync) {
    _clock.addListener(_ticked);
  }

  final CloudySpringClock _clock;
  List<CloudyCodeSign> _here = [];
  final List<CloudyCodeSign> _going = [];

  /// The light on the boxes.
  late final CloudyLights lights = CloudyLights(_clock);

  late final CloudySpring _caret = CloudySpring(_clock, 0);
  late final CloudySpring _side = CloudySpring(_clock, 0);

  /// The number of the caret's box, on its way between two of them too.
  double get caret => _caret.value;

  /// Whether the caret stands before the sign of its box, -1, after it, 1, or
  /// in the middle of an empty one, 0.
  double get side => _side.value;

  /// The signs there are, those on their way out first.
  Iterable<CloudyCodeSign> get signs => [..._going, ..._here];

  /// How many signs the code has.
  int get length => _here.length;

  /// The sign that belongs in box [i]; null in an empty one.
  CloudyCodeSign? operator [](int i) => i < _here.length ? _here[i] : null;

  // One after the other where several come at once.
  static const double _apart = 0.03;

  /// Goes over to [now]. Under [still] nothing travels: signs come and go where
  /// they stand.
  void take(List<String> now, {required bool still}) {
    final had = _here;
    var head = 0;
    while (head < math.min(had.length, now.length) &&
        had[head].text == now[head]) {
      head++;
    }
    var tail = 0;
    while (tail < math.min(had.length, now.length) - head &&
        had[had.length - 1 - tail].text == now[now.length - 1 - tail]) {
      tail++;
    }
    if (had.length == now.length && head == now.length) return;
    final gone = had.sublist(head, had.length - tail);
    final come = now.sublist(head, now.length - tail);
    for (final (i, sign) in gone.indexed) {
      sign
        .._gives = i < come.length
        .._there.go(0, spring: CloudyMotion.fingerDown);
    }
    _going.addAll(gone);
    _here = [
      ...had.take(head),
      for (final (i, sign) in come.indexed)
        CloudyCodeSign._(
          sign,
          CloudySpring(_clock, (head + i).toDouble()),
          CloudySpring(_clock, 0)
            ..go(1, after: i * _apart, spring: CloudyMotion.fingerDown),
        ),
      ...had.skip(had.length - tail),
    ];
    for (final (i, sign) in _here.indexed) {
      still ? sign._box.hold(i.toDouble()) : sign._box.go(i.toDouble());
    }
    notifyListeners();
  }

  /// Puts the signs [now] in their boxes at once.
  void stand(List<String> now) {
    _going.clear();
    _here = [
      for (final (i, sign) in now.indexed)
        CloudyCodeSign._(
          sign,
          CloudySpring(_clock, i.toDouble()),
          CloudySpring(_clock, 1),
        ),
    ];
  }

  /// Sends the caret to box [i], on the [side] of its sign.
  void caretTo(int i, {required double side, required bool still}) {
    for (final (spring, to) in [(_caret, i.toDouble()), (_side, side)]) {
      still ? spring.hold(to) : spring.go(to, spring: CloudyMotion.fingerDown);
    }
    notifyListeners();
  }

  void _ticked() {
    _going.removeWhere((sign) => !sign._there.moving);
    notifyListeners();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }
}

/// What the boxes and their signs are painted in.
typedef CloudyCodeInks = ({
  Color rest,
  Color lit,
  Color wrong,
  Color wrongLit,
  Color taken,
  Color sign,
  Color quiet,
  Color caret,
  Color check,
  Map<int, CloudyChannels> declared,
});

/// How the code stands, each a share that is on its way.
typedef CloudyCodeStand = ({
  ValueListenable<double> wrong,
  ValueListenable<double> taken,
  ValueListenable<double> busy,
  ValueListenable<double> nudge,
  ValueListenable<double> caret,
});

/// The boxes of a code, with [child], its [CloudyCodeSigns], over them.
class CloudyCodeCells extends SingleChildRenderObjectWidget {
  /// Constructs the boxes.
  const CloudyCodeCells({
    required this.groups,
    required this.scaler,
    required this.moves,
    required this.stand,
    required this.blink,
    required this.inks,
    required super.child,
    super.key,
  });

  /// The sizes of the groups.
  final List<int> groups;

  /// The reader's text size.
  final TextScaler scaler;

  /// What moves in them.
  final CloudyCodeMoves moves;

  /// How the code stands.
  final CloudyCodeStand stand;

  /// The caret's blink.
  final CloudyBlink blink;

  /// Their colours.
  final CloudyCodeInks inks;

  @override
  RenderCloudyCodeCells createRenderObject(BuildContext context) =>
      RenderCloudyCodeCells(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyCodeCells renderObject,
  ) => renderObject.take(this);
}

/// The render object of [CloudyCodeCells].
class RenderCloudyCodeCells extends RenderProxyBox {
  /// Draws [_cells].
  RenderCloudyCodeCells(this._cells);

  CloudyCodeCells _cells;
  late CloudyCodeShape _shape;

  Listenable get _repaint {
    final (:wrong, :taken, :busy, :nudge, :caret) = _cells.stand;
    return Listenable.merge([
      _cells.moves,
      _cells.blink,
      wrong,
      taken,
      nudge,
      caret,
    ]);
  }

  late Listenable _heard = _repaint;

  /// Takes what the boxes are now.
  void take(CloudyCodeCells cells) {
    final before = _cells;
    if (attached) _heard.removeListener(markNeedsPaint);
    _cells = cells;
    _heard = _repaint;
    if (attached) _heard.addListener(markNeedsPaint);
    if (!listEquals(before.groups, cells.groups) ||
        before.scaler != cells.scaler) {
      markNeedsLayout();
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _heard.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _heard.removeListener(markNeedsPaint);
    super.detach();
  }

  CloudyCodeShape _shapeIn(double width) =>
      CloudyCodeShape(width, groups: _cells.groups, scaler: _cells.scaler);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _shapeIn(double.infinity).size.width;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _shapeIn(width).tall;

  @override
  double computeMaxIntrinsicHeight(double width) => _shapeIn(width).tall;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(_shapeIn(constraints.maxWidth).size);

  @override
  void performLayout() {
    _shape = _shapeIn(constraints.maxWidth);
    size = constraints.constrain(_shape.size);
    child!.layout(BoxConstraints.tight(_shape.size));
  }

  /// Box [i].
  Rect cellRect(int i) => _shape[i];

  /// The box nearest to [dx].
  int cellAt(double dx) => _shape.nearest(dx);

  /// How much box [i] is the one that is typed in.
  double litOf(int i) => _cells.moves.lights[i];

  /// What the boxes are painted in now, but for the one that is typed in.
  Color get fill => _fill(0);

  /// How much of the caret is there.
  double get caretShown =>
      _cells.stand.caret.value.clamp(0.0, 1.0) * _cells.blink.value;

  static const double _caretWide = 2;

  // How far the caret stands past a sign's middle, in px.
  static const double _caretGap = 4;

  /// Where the caret stands.
  Rect get caretRect {
    final moves = _cells.moves;
    final off =
        moves.side * (_shape.sign * CloudyCodeShape._advance / 2 + _caretGap);
    return Rect.fromCenter(
      center: Offset(_shape.middle(moves.caret) + off, _shape.tall / 2),
      width: _caretWide,
      height: _shape.sign * CloudyType.cell.height!,
    );
  }

  Color _fill(double lit) {
    final (
      :rest,
      lit: up,
      :wrong,
      :wrongLit,
      :taken,
      :declared,
      sign: _,
      quiet: _,
      caret: _,
      check: _,
    ) = _cells.inks;
    final stand = _cells.stand;
    Color mix(Color a, Color b, double t) =>
        cloudyOklabLerp(a, b, t.clamp(0.0, 1.0), declared);
    return mix(
      mix(mix(rest, up, lit), mix(wrong, wrongLit, lit), stand.wrong.value),
      taken,
      stand.taken.value,
    );
  }

  // Box [i], grown together with its neighbours as far as the code is [taken]:
  // nothing is left to fill in.
  RRect _boxAt(int i, double taken) {
    final box = _shape[i];
    final last = _shape.lefts.length - 1;
    // Half the way to the next one, and a hair over it, or the seam shows.
    double reach(int next) => taken == 0
        ? 0
        : ((_shape.lefts[next] - box.left).abs() - _shape.wide) / 2 * taken +
              (taken == 1 ? 0.5 : 0);
    final before = i == 0 ? 0.0 : reach(i - 1);
    final after = i == last ? 0.0 : reach(i + 1);
    Radius corner({required bool outer}) => Radius.circular(
      outer ? CloudyRadii.cell : CloudyRadii.cell * (1 - taken),
    );
    return RRect.fromRectAndCorners(
      Rect.fromLTRB(box.left - before, box.top, box.right + after, box.bottom),
      topLeft: corner(outer: i == 0),
      bottomLeft: corner(outer: i == 0),
      topRight: corner(outer: i == last),
      bottomRight: corner(outer: i == last),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final CloudyCodeCells(:moves, :stand, :inks, :blink) = _cells;
    final at = offset + Offset(stand.nudge.value, 0);
    for (var i = 0; i < _shape.lefts.length; i++) {
      context.canvas.drawRRect(
        _boxAt(i, stand.taken.value.clamp(0.0, 1.0)).shift(at),
        Paint()..color = _fill(moves.lights[i]),
      );
    }
    context.paintChild(child!, at);
    blink.painted();
    final shown = caretShown;
    if (shown > 0) {
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(
          caretRect.shift(at),
          const Radius.circular(_caretWide / 2),
        ),
        Paint()..color = inks.caret.withValues(alpha: inks.caret.a * shown),
      );
    }
    _paintCheck(context.canvas, at);
  }

  // The check comes in the middle once the signs are gone.
  void _paintCheck(Canvas canvas, Offset at) {
    final come = (2 * _cells.stand.taken.value - 1).clamp(0.0, 1.0);
    if (come == 0) return;
    final side = CloudyType.figure.fontSize!;
    final pen = Paint()
      ..color = _cells.inks.check
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = cloudyIconStrokeWidth(16) * 1.25;
    canvas
      ..save()
      ..translate(
        at.dx + (_shape.size.width - side) / 2,
        at.dy + (_shape.tall - side) / 2,
      )
      ..scale(side / 16);
    for (final line in cloudyIconPaths(CloudyIcons.check)) {
      for (final part in line.computeMetrics()) {
        canvas.drawPath(part.extractPath(0, part.length * come), pen);
      }
    }
    canvas.restore();
  }

  /// Where the sign of box [i] is written; null in an empty one.
  Rect? glyphRect(int i) => i >= _shape.lefts.length || _cells.moves[i] == null
      ? null
      : Rect.fromCenter(
          center: _shape[i].center,
          width: _shape.sign * CloudyCodeShape._advance,
          height: _shape.sign * CloudyType.cell.height!,
        );
}

/// The signs in the boxes, as large as those.
class CloudyCodeSigns extends LeafRenderObjectWidget {
  /// Constructs the signs.
  const CloudyCodeSigns({
    required this.groups,
    required this.scaler,
    required this.bold,
    required this.still,
    required this.moves,
    required this.stand,
    required this.inks,
    super.key,
  });

  /// See [CloudyCodeCells.groups].
  final List<int> groups;

  /// See [CloudyCodeCells.scaler].
  final TextScaler scaler;

  /// Whether the reader wants bold text.
  final bool bold;

  /// Whether nothing may travel.
  final bool still;

  /// See [CloudyCodeCells.moves].
  final CloudyCodeMoves moves;

  /// See [CloudyCodeCells.stand].
  final CloudyCodeStand stand;

  /// See [CloudyCodeCells.inks].
  final CloudyCodeInks inks;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderSigns(this);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) =>
      (renderObject as _RenderSigns).take(this);
}

class _RenderSigns extends RenderBox {
  _RenderSigns(this._signs);

  CloudyCodeSigns _signs;
  late Listenable _heard = _repaint;

  Listenable get _repaint =>
      Listenable.merge([_signs.moves, _signs.stand.busy, _signs.stand.taken]);

  void take(CloudyCodeSigns signs) {
    if (attached) _heard.removeListener(markNeedsPaint);
    _signs = signs;
    _heard = _repaint;
    if (attached) _heard.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _heard.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _heard.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  // How far a sign rises into its box.
  static const double _rise = 10;

  @override
  void paint(PaintingContext context, Offset offset) {
    final CloudyCodeSigns(:moves, :stand, :inks, :still) = _signs;
    final shape = CloudyCodeShape(
      size.width,
      groups: _signs.groups,
      scaler: _signs.scaler,
    );
    final left = 1 - (2 * stand.taken.value).clamp(0.0, 1.0);
    if (left == 0) return;
    final ink = cloudyOklabLerp(
      inks.sign,
      inks.quiet,
      stand.busy.value.clamp(0.0, 1.0),
      inks.declared,
    );
    for (final sign in moves.signs) {
      final there = sign.there * left;
      if (there == 0 || sign.box > shape.lefts.length - 1) continue;
      final text = TextPainter(
        text: TextSpan(
          text: sign.text,
          style: CloudyType.cell.copyWith(
            inherit: false,
            color: ink.withValues(alpha: ink.a * there),
            fontSize: shape.sign,
            fontWeight: _signs.bold ? FontWeight.bold : null,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      text
        ..paint(
          context.canvas,
          offset +
              Offset(
                shape.middle(sign.box) - text.width / 2,
                (shape.tall - text.height) / 2 + (still ? 0 : sign.off * _rise),
              ),
        )
        ..dispose();
    }
  }
}
