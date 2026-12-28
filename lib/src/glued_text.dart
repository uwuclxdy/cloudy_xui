// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Runs of text that are more than their letters: a code word on its ground, an
// address that breaks only after a dot, and a link. All are plain text in the
// paragraph they stand in, so the punctuation behind one stays with it, a
// selection runs through it and a growing paragraph lays out no box of its own
// for it.
//
// The line breaker is steered with characters nobody sees: U+FEFF joins, a
// no-break space gives a code word's ground its room, and a thin space of no
// width lets a line end after a dot. Both fonts of the package hold the ones
// they are set in, so no other font is asked for them. A screen reader hears
// the plain words, and a copy holds the plain words.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:ui' show BoxHeightStyle;

import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyReaderTap;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const String _joiner = '\u{FEFF}';
const String _room = '\u{00A0}';
const String _hinge = '\u{2009}';

// A blank of the code's own that looks like one put into it here.
final RegExp _ownBlank = RegExp('^[$_room$_hinge]');

// A sign that is written out and a blank of the code's own, with the joiners
// [_drawnSeams] leaves round them, and whatever nobody sees.
final RegExp _hidden = RegExp(
  '$_joiner{2}<${_joiner}U$_joiner\\+$_joiner([0-9A-F]{4})$_joiner>$_joiner{2}'
  '|$_joiner{2,}([$_room$_hinge])'
  '|$_joiner[\\u2066\\u2067\\u2069]'
  '|$_room$_joiner|$_joiner$_room|$_joiner$_hinge|$_joiner',
);

/// The words that [drawn] was made of. Internal.
String cloudyPlainWords(String drawn) => drawn
    .replaceFirst(_cutHinge, '')
    .replaceAllMapped(
      _hidden,
      (part) => switch (part[1]) {
        final sign? => String.fromCharCode(int.parse(sign, radix: 16)),
        null => part[2] ?? '',
      },
    );

// A part of the text may begin between a joiner and its hinge.
final RegExp _cutHinge = RegExp('^$_hinge');

/// Stands where a text says nothing, as high as a line of it: something with
/// no sign at all is passed over by a selection. Internal.
const TextSpan cloudyNoWords = TextSpan(
  text: _joiner,
  style: TextStyle(fontFamily: CloudyType.monoFamily),
  semanticsLabel: '',
);

final RegExp _letter = RegExp(r'^[A-Za-z0-9_]$');

/// [text] cut wherever a line could break in it.
List<String> _seams(String text) {
  final pieces = <String>[];
  final piece = StringBuffer();
  var word = false;
  for (final cluster in text.characters) {
    final letter = _letter.hasMatch(cluster);
    if (piece.isNotEmpty && !(word && letter)) {
      pieces.add(piece.toString());
      piece.clear();
    }
    piece.write(cluster);
    word = letter;
  }
  if (piece.isNotEmpty) pieces.add(piece.toString());
  return pieces;
}

/// Whether [code] has signs or letters that do not run on to the right. What is
/// drawn of it then stands between two signs that keep it from the text round
/// it.
bool _turns(String code) => !CloudyCodeText(code).plain;

/// The seams of [code] as it is drawn. Pieces of nothing leave joiners round
/// what stands there for something else, by which a copy knows it.
List<String> _drawnSeams(String code) {
  final drawn = CloudyCodeText(code);
  final pieces = <String>[];
  void add(int from, int to) {
    for (final piece in _seams(drawn.shown.substring(from, to))) {
      if (_isolates.hasMatch(piece)) pieces.add('');
      if (_ownBlank.hasMatch(piece)) pieces.addAll(const ['', '']);
      pieces.add(piece);
    }
  }

  var at = 0;
  for (final (:start, :end) in drawn.written) {
    add(at, start);
    pieces.addAll(const ['', '']);
    add(start, end);
    pieces.addAll(const ['', '']);
    at = end;
  }
  add(at, drawn.shown.length);
  return pieces;
}

final RegExp _isolates = RegExp(r'[\u2067\u2069]');

/// Text that breaks nowhere, or only at its hinges. Internal.
sealed class CloudyGluedSpan extends TextSpan {
  const CloudyGluedSpan({super.style, super.children});
}

/// A code word: mono, on a ground of its own, unbroken while it fits a line.
/// Internal: `CloudyProse.code` hands it out.
final class CloudyCodeSpan extends CloudyGluedSpan {
  /// Constructs the span of [code].
  CloudyCodeSpan(String code)
    : super(
        style: CloudyType.codeWord.copyWith(fontFeatures: cloudyCodeFeatures),
        children: [
          const TextSpan(
            text: '$_room$_joiner',
            style: _roomStyle,
            semanticsLabel: '',
          ),
          TextSpan(
            text: [
              if (_turns(code)) ...const ['', cloudyFromLeft],
              ..._drawnSeams(code),
              if (_turns(code)) cloudyFromLeftEnd,
            ].join(_joiner),
            semanticsLabel: code,
          ),
          const TextSpan(
            text: '$_joiner$_room',
            style: _roomStyle,
            semanticsLabel: '',
          ),
        ],
      );

  /// How far the ground reaches past the word on both sides.
  static const double room = 4;

  // The mono face is 0.6 em wide throughout.
  static const TextStyle _roomStyle = TextStyle(fontSize: room / 0.6);
}

/// An address that breaks only after a dot. Internal: `CloudyProse.address`
/// hands it out.
final class CloudyAddressSpan extends CloudyGluedSpan {
  /// Constructs the span of [address].
  CloudyAddressSpan(String address)
    : super(
        children: [
          if (_turns(address)) ...const [_join, TextSpan(text: cloudyFromLeft)],
          for (final (i, piece) in _dotPieces(address).indexed) ...[
            if (i > 0) ...const [
              _join,
              TextSpan(
                text: _hinge,
                style: TextStyle(fontSize: _none),
                semanticsLabel: '',
              ),
            ],
            for (final (j, part) in _drawnSeams(piece).indexed) ...[
              if (j > 0) _join,
              TextSpan(text: part),
            ],
          ],
          if (_turns(address)) ...const [
            _join,
            TextSpan(text: cloudyFromLeftEnd),
          ],
        ],
      );

  // Too small to take room or to stretch the line.
  static const double _none = 0.01;

  // The sans has no joiner, so it is set in the mono.
  static const TextSpan _join = TextSpan(
    text: _joiner,
    style: TextStyle(fontFamily: CloudyType.monoFamily, fontSize: _none),
    semanticsLabel: '',
  );

  /// [address] cut after each dot, between grapheme clusters only.
  static List<String> _dotPieces(String address) {
    final pieces = <String>[];
    final piece = StringBuffer();
    for (final cluster in address.characters) {
      piece.write(cluster);
      if (cluster.startsWith('.')) {
        pieces.add(piece.toString());
        piece.clear();
      }
    }
    if (piece.isNotEmpty) pieces.add(piece.toString());
    return pieces;
  }
}

/// Words that open an address. Internal: `CloudyProse.link` hands it out, and
/// the paragraph round it makes the press.
@immutable
final class CloudyLinkSpan extends CloudyGluedSpan {
  /// Constructs the span of [words].
  CloudyLinkSpan(this.words, {required this.address, required this.onOpen})
    : super(children: [TextSpan(text: words)]);

  /// What is read.
  final String words;

  /// Where it leads.
  final String address;

  /// Opens the address.
  final ValueChanged<String> onOpen;

  @override
  bool operator ==(Object other) =>
      other is CloudyLinkSpan &&
      other.words == words &&
      other.address == address &&
      other.onOpen == onOpen;

  @override
  int get hashCode => Object.hash(words, address, onOpen);
}

/// Code is read sign by sign: no two of them melt into one. Internal.
const List<FontFeature> cloudyCodeFeatures = [
  FontFeature.disable('calt'),
  FontFeature.disable('liga'),
];

/// The quiet ground of a pill and of a code word, on whatever it lies on.
/// Internal.
Color cloudyQuietInk(CloudyPalette p) =>
    CloudyMix.tint(p.ink, _quiet, p.tintGround, p);

const double _quiet = 0.13;

/// Visits [span] and all it holds, front to back, until [visit] says false.
/// `InlineSpan.visitChildren` passes over a span with no text of its own.
bool _walk(InlineSpan span, bool Function(InlineSpan part) visit) =>
    visit(span) && span.visitDirectChildren((part) => _walk(part, visit));

/// Whether [span] holds a run this file has to draw or to clean up. Internal.
bool cloudyHoldsGlue(InlineSpan span) =>
    !_walk(span, (part) => part is! CloudyGluedSpan);

/// Whether [span] holds words that open an address. Internal.
bool cloudyHoldsLink(InlineSpan span) =>
    !_walk(span, (part) => part is! CloudyLinkSpan);

/// A paragraph that holds glued runs: it draws the ground of each code word,
/// makes the links pressable and hands a selection the plain words. Internal.
class CloudyGluedText extends StatefulWidget {
  /// Constructs the paragraph.
  const CloudyGluedText(
    this.span, {
    required this.style,
    super.key,
    this.strut,
  });

  /// What every line of it is as high as; null is what stands in it.
  final StrutStyle? strut;

  /// The text.
  final InlineSpan span;

  /// Its style.
  final TextStyle style;

  @override
  State<CloudyGluedText> createState() => _CloudyGluedTextState();
}

class _CloudyGluedTextState extends State<CloudyGluedText> {
  final CloudyPlainWords _words = CloudyPlainWords();

  /// The press of each link, in their order, and which of them is under a
  /// finger.
  final List<TapGestureRecognizer> _links = [];
  int? _held;

  @override
  void didUpdateWidget(CloudyGluedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.span != widget.span) _held = null;
  }

  @override
  void dispose() {
    for (final link in _links) {
      link.dispose();
    }
    _words.dispose();
    super.dispose();
  }

  void _hold(int? link) {
    if (mounted && _held != link) setState(() => _held = link);
  }

  /// [span] with a press and the look of one in the place of each link.
  InlineSpan _pressable(InlineSpan span, CloudyPalette p) {
    if (!cloudyHoldsLink(span)) return span;
    var count = 0;
    InlineSpan dress(InlineSpan span) {
      if (span is CloudyLinkSpan) {
        final i = count++;
        if (i == _links.length) {
          _links.add(
            TapGestureRecognizer(debugOwner: this)
              ..onTapDown = ((_) => _hold(i))
              ..onTapUp = ((_) => _hold(null))
              ..onTapCancel = (() => _hold(null)),
          );
        }
        return TextSpan(
          text: span.words,
          recognizer: _links[i]
            ..onTap = cloudyReaderTap(() => span.onOpen(span.address)),
          mouseCursor: SystemMouseCursors.click,
          style: TextStyle(
            color: p.accentText,
            decoration: TextDecoration.underline,
            decorationColor: p.accentText.withValues(alpha: 0.5),
          ),
        );
      }
      if (span is! TextSpan || span is CloudyGluedSpan) return span;
      final children = span.children;
      if (children == null) return span;
      return TextSpan(
        text: span.text,
        style: span.style,
        recognizer: span.recognizer,
        mouseCursor: span.mouseCursor,
        semanticsLabel: span.semanticsLabel,
        locale: span.locale,
        spellOut: span.spellOut,
        children: [for (final child in children) dress(child)],
      );
    }

    return dress(span);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // On a block it stands off that block, which may be as light as this
    // ground is on the page.
    final block = CloudyGround.maybeOf(context)?.fills(p).rest;
    final text = _GluedText(
      _pressable(widget.span, p),
      source: widget.span,
      held: _held,
      style: widget.style,
      strutStyle: widget.strut,
      ground: block == null
          ? cloudyQuietInk(p)
          : CloudyMix.tint(p.ink, _quiet, block, p),
    );
    if (SelectionContainer.maybeOf(context) == null) return text;
    return SelectionContainer(delegate: _words, child: text);
  }
}

/// A value a machine reads, in the letters of code: left to right in any
/// language, broken only after a dot, and never cut short by the text style it
/// stands in. Internal.
class CloudyMachineValue extends StatelessWidget {
  /// Constructs the value.
  const CloudyMachineValue(
    this.value, {
    required this.color,
    super.key,
    this.style = CloudyType.codeLines,
  });

  /// The value.
  final String value;

  /// Its letters.
  final TextStyle style;

  /// Its colour.
  final Color color;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(inherit: false),
    overflow: TextOverflow.visible,
    textHeightBehavior: const TextHeightBehavior(),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: CloudyGluedText(
        CloudyAddressSpan(value),
        style: style.copyWith(color: color, fontFeatures: cloudyCodeFeatures),
      ),
    ),
  );
}

/// The words of one [CloudyGluedText]. What it hands out is what was read.
/// Internal.
class CloudyPlainWords extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    if (content == null) return null;
    final drawn = content.plainText.replaceAll(_cutRoom, '');
    return SelectedContent(plainText: cloudyPlainWords(drawn));
  }

  // A part of the text may begin or end in the room of a code word.
  static final RegExp _cutRoom = RegExp('^$_room|(?<!$_joiner)$_room\$');
}

// `Text` resolves the style, the text scale, bold text and the spacing
// overrides; its bare `RichText` hands them to the paragraph here.
class _GluedText extends Text {
  const _GluedText(
    super.textSpan, {
    required this.source,
    required this.held,
    required super.style,
    required super.strutStyle,
    required this.ground,
  }) : super.rich(textAlign: TextAlign.start);

  final InlineSpan source;
  final int? held;
  final Color ground;

  @override
  Widget build(BuildContext context) {
    final registrar = SelectionContainer.maybeOf(context);
    final Widget paragraph = SelectionContainer.disabled(
      child: Builder(
        builder: (context) => _Paragraph.of(
          super.build(context) as RichText,
          source: source,
          held: held,
          ground: ground,
          registrar: registrar,
        ),
      ),
    );
    if (registrar == null) return paragraph;
    return MouseRegion(
      cursor:
          DefaultSelectionStyle.of(context).mouseCursor ??
          SystemMouseCursors.text,
      child: paragraph,
    );
  }
}

class _Paragraph extends RichText {
  _Paragraph.of(
    RichText text, {
    required this.source,
    required this.held,
    required this.ground,
    required SelectionRegistrar? registrar,
  }) : super(
         text: text.text,
         textAlign: text.textAlign,
         textDirection: text.textDirection,
         softWrap: text.softWrap,
         overflow: text.overflow,
         textScaler: text.textScaler,
         maxLines: text.maxLines,
         locale: text.locale,
         strutStyle: text.strutStyle,
         textWidthBasis: text.textWidthBasis,
         textHeightBehavior: text.textHeightBehavior,
         selectionRegistrar: registrar,
         selectionColor: text.selectionColor,
       );

  /// The span as it was handed in: a spacing override rebuilds `text` from
  /// plain spans, at the same places.
  final InlineSpan source;

  /// The link under a finger, counted from the first.
  final int? held;
  final Color ground;

  // Where what lies on a ground stands in the text: the code words, and the
  // link under a finger.
  List<TextSelection> _words() {
    final words = <TextSelection>[];
    var at = 0;
    var link = 0;
    _walk(source, (part) {
      if (part is CloudyCodeSpan || part is CloudyLinkSpan && link++ == held) {
        final length = part.toPlainText(includeSemanticsLabels: false).length;
        words.add(TextSelection(baseOffset: at, extentOffset: at + length));
      }
      at += switch (part) {
        TextSpan(:final text) => text?.length ?? 0,
        _ => 1,
      };
      return true;
    });
    return words;
  }

  @override
  _RenderGlued createRenderObject(BuildContext context) {
    final paragraph = _RenderGlued(
      text,
      textDirection: textDirection ?? Directionality.of(context),
    );
    updateRenderObject(context, paragraph);
    return paragraph;
  }

  @override
  void updateRenderObject(BuildContext context, _RenderGlued renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.takeWords(_words(), ground);
  }
}

class _RenderGlued extends RenderParagraph {
  _RenderGlued(super.text, {required super.textDirection});

  List<TextSelection> _words = const [];
  Color _ground = const Color(0x00000000);
  List<RRect>? _grounds;

  void takeWords(List<TextSelection> words, Color ground) {
    if (ground == _ground && listEquals(words, _words)) return;
    _words = words;
    _grounds = null;
    _ground = ground;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    super.performLayout();
    _grounds = null;
  }

  // The ground is the line less a pixel on both sides, so those of two lines
  // stay apart.
  static const double _height = 20 / 13;

  List<RRect> _measure() {
    final height = textScaler.scale(CloudyType.codeWord.fontSize!) * _height;
    final lines = <Rect>[];
    for (final word in _words) {
      // One box for each run of a line: the room, the word, the room.
      final first = lines.length;
      for (final box in getBoxesForSelection(
        word,
        boxHeightStyle: BoxHeightStyle.max,
      )) {
        final rect = box.toRect();
        if (rect.width <= 0) continue;
        if (lines.length > first && (lines.last.top - rect.top).abs() < 1) {
          lines.last = lines.last.expandToInclude(rect);
        } else {
          lines.add(rect);
        }
      }
      // A word wider than a line leaves its room behind on the line before.
      final room = textScaler.scale(CloudyCodeSpan.room);
      if (lines.length > first + 1 && lines[first].width < 1.5 * room) {
        lines.removeAt(first);
      }
    }
    return [
      for (final line in lines)
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: line.center,
            width: line.width,
            height: height,
          ),
          const Radius.circular(CloudyRadii.word),
        ),
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paint = Paint()..color = _ground;
    for (final ground in _grounds ??= _measure()) {
      context.canvas.drawRRect(ground.shift(offset), paint);
    }
    super.paint(context, offset);
  }
}
