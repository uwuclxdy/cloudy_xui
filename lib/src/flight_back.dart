// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A message on its way back into the typing box: the way out, played the other
// way round. It leaves as it stands, its words break their lines as the box
// does, and its ground takes the box's tone and is the box's own at the end. So
// nothing has to go once it is there, and since it is whole from the start on,
// it covers what it passes instead of mixing with it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/flight_lines.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';

/// What a message looked like when it set out. It is taken off the message,
/// which leaves the page in the same frame.
typedef CloudyMessageLook = ({
  RenderParagraph words,
  Rect place,
  BoxDecoration ground,
  Rect groundPlace,
});

/// How wide the lines of [field] are: the room it keeps for its caret is none
/// of theirs. Internal.
double cloudyLinesOf(RenderEditable field) =>
    field.size.width - field.cursorWidth - 1;

/// The words of a message and what they lie on, on their way home. Internal.
class CloudyWordsBack {
  /// [look] goes back to a box of the tone [box]. It stood as strong as
  /// [strength], and [dressed] says how much of the message it had put on: less
  /// than all of it when it turns round on its way out.
  CloudyWordsBack(
    CloudyMessageLook look, {
    required this.palette,
    required this.box,
    required this.strength,
    required this.dressed,
    required this.anew,
  }) : _span = look.words.text,
       _direction = look.words.textDirection,
       _scaler = look.words.textScaler,
       _strut = look.words.strutStyle,
       _room = look.words.constraints.maxWidth,
       _tone = look.ground.color ?? box,
       _corners = (look.ground.borderRadius ?? BorderRadius.zero).resolve(
         look.words.textDirection,
       ),
       _around = EdgeInsets.fromLTRB(
         look.place.left - look.groundPlace.left,
         look.place.top - look.groundPlace.top,
         look.groundPlace.right - look.place.right,
         look.groundPlace.bottom - look.place.bottom,
       );

  /// The tones both are declared in.
  final CloudyPalette palette;

  /// The tone of the box.
  final Color box;

  /// How strong the message stood.
  final double strength;

  /// How much of the message it wore.
  final double dressed;

  /// How far its words were in breaking their lines as the message does.
  final double anew;

  final InlineSpan _span;
  final TextDirection _direction;
  final TextScaler _scaler;
  final StrutStyle? _strut;
  final double _room;
  final Color _tone;
  final BorderRadius _corners;
  final EdgeInsets _around;

  // As far as the words of the box have nothing round them.
  static const EdgeInsets _inBox = EdgeInsets.symmetric(
    horizontal: CloudySpace.inset,
    vertical: CloudySpace.nested,
  );

  late final TextPainter _said = _set(_span, _strut, _room);
  double? _wide;
  CloudyLinesAnew? _lines;
  TextPainter? _typed;

  TextPainter _set(InlineSpan text, StrutStyle? strut, double most) =>
      TextPainter(
        text: text,
        textDirection: _direction,
        textScaler: _scaler,
        strutStyle: strut,
      )..layout(maxWidth: most);

  void _read(RenderEditable field) {
    final wide = cloudyLinesOf(field);
    if (wide == _wide) return;
    _wide = wide;
    _lines?.dispose();
    _lines = CloudyLinesAnew.between(
      _span,
      from: wide,
      to: _room,
      direction: _direction,
      scaler: _scaler,
      strut: _strut,
    );
    _typed?.dispose();
    _typed = null;
    final style = _span.style;
    final its = field.text?.style;
    // A command wears another face than the box does.
    if (style?.fontFamily != its?.fontFamily ||
        style?.fontSize != its?.fontSize) {
      _typed = _set(field.text!, field.strutStyle, wide);
    }
  }

  static double _part(double way, double from, double to) =>
      ((way - from) / (to - from)).clamp(0.0, 1.0);

  static double _soft(double t) => t * t * (3 - 2 * t);

  /// How much of its way sideways is left, [way] of the way on to [field]: its
  /// far edge stays put while its lines change. Null where they do not.
  double? aside(double way, RenderEditable? field) {
    if (field != null) _read(field);
    final lines = _lines;
    if (lines == null) return null;
    final all = lines.edge(anew);
    return all < 0.02 ? null : lines.edge(_anewAt(way)) / all;
  }

  double _anewAt(double way) => anew * (1 - _part(way, 0.06, 0.92));

  /// From where on it looks as the box does.
  static const double turned = 0.95;

  /// Where its ground is, [way] of the way on to [field], its words beginning
  /// at [corner]: the upper corner of the side they begin at. Before that field
  /// is known it stands as it did. Longer than what the box shows, it ends at
  /// [foot], where the lines of the box will end.
  Rect groundAt(
    Offset corner,
    double way,
    RenderEditable? field, {
    double foot = double.infinity,
  }) => _pose(corner, way, field, foot).ground;

  ({double anew, double worn, Rect ground, Rect words}) _pose(
    Offset corner,
    double way,
    RenderEditable? field,
    double foot,
  ) {
    if (field != null) _read(field);
    final share = _anewAt(way);
    final worn = dressed * (1 - _soft(_part(way, 0.1, 0.85)));
    final more = _lines?.more(share) ?? Offset.zero;
    // The box can show fewer lines than there are, and be scrolled.
    final above = field?.offset.pixels ?? 0.0;
    final end = _typed?.height ?? _said.height + (_lines?.more(0).dy ?? 0);
    final below = math.max(0, end - above - (field?.size.height ?? end));
    final last = _soft(_part(way, 0.1, 0.9));
    final height =
        _said.height +
        more.dy +
        (_typed == null ? 0 : (_typed!.height - _said.height) * last);
    final width = _said.width + more.dx;
    final top = corner.dy + above * last;
    final words = Rect.fromLTRB(
      _direction == TextDirection.ltr ? corner.dx : corner.dx - width,
      top,
      _direction == TextDirection.ltr ? corner.dx + width : corner.dx,
      math.max(top, math.min(corner.dy + height - below * last, foot)),
    );
    final around = EdgeInsets.lerp(_inBox, _around, worn)!;
    return (
      anew: share,
      worn: worn,
      ground: around.inflateRect(words),
      words: words,
    );
  }

  /// Draws it with its words beginning at [corner], see [groundAt]. [gone] is
  /// how far it has come: it stands whole from the first bit of that on.
  void paint(
    PaintingContext context,
    Offset corner,
    double way,
    RenderEditable? field, {
    double gone = 0,
    double foot = double.infinity,
  }) {
    final (:anew, :worn, :ground, :words) = _pose(corner, way, field, foot);
    final pale = dressed * (1 - strength) * (1 - _part(gone, 0, 0.12));
    void draw(PaintingContext context, Offset offset) {
      final tone = cloudyOklabLerp(box, _tone, worn, palette.declared);
      final canvas = context.canvas
        ..drawRRect(
          BorderRadius.lerp(
            const BorderRadius.all(Radius.circular(CloudyRadii.message)),
            _corners,
            worn,
          )!.toRRect(ground.shift(offset)),
          Paint()..color = tone,
        )
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            ground.left,
            words.top,
            ground.right,
            words.bottom,
          ).shift(offset),
        );
      final left = _direction == TextDirection.ltr ? 0.0 : -_said.width;
      final at = corner.translate(left, 0) + offset;
      final typed = _typed;
      final goes = typed == null ? 0.0 : _part(way, 0.6, 0.74);
      if (goes < 1) {
        switch (_lines) {
          case final lines?:
            lines.paint(canvas, at, anew, tone);
          case null:
            _said.paint(canvas, at);
        }
      }
      if (goes > 0) {
        // The one has gone before the other comes.
        final comes = _part(way, 0.74, 0.9);
        final veil = Paint()
          ..color = tone.withValues(alpha: goes < 1 ? goes : 1 - comes);
        if (goes == 1) {
          typed!.paint(
            canvas,
            corner.translate(
                  _direction == TextDirection.ltr ? 0 : -typed.width,
                  0,
                ) +
                offset,
          );
        }
        canvas.drawRect(ground.shift(offset), veil);
      }
      canvas.restore();
    }

    if (pale < 0.004) return draw(context, Offset.zero);
    context.pushOpacity(Offset.zero, ((1 - pale) * 255).round(), draw);
  }

  /// Frees its texts.
  void dispose() {
    _said.dispose();
    _lines?.dispose();
    _typed?.dispose();
  }
}
