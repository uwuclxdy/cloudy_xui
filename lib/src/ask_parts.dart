// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The small parts the question card and the permission card share: a button, a
// line that says how things stand, a pill. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/ask_ground.dart';
import 'package:cloudy_xui/src/ask_motion.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';

/// The drawn question, also used for the name of a press. Its source stays
/// on the question and the option as their answer keys.
class CloudyAskText {
  /// Reads marks in [source] unless this is a permission.
  CloudyAskText(this.source, {bool marks = true})
    : _span = marks ? _read(source) : null;

  /// The original words.
  final String source;
  final TextSpan? _span;

  /// What the reader hears, including the literal contents of code.
  String get spoken => _span?.toPlainText() ?? source;

  /// Keeps the plain text path for a question without a pair.
  Widget draw(TextStyle style) => switch (_span) {
    null => Text(source, style: style),
    final span => CloudyGluedText(span, style: style),
  };

  static final RegExp _sign = RegExp(
    r'`([^\S\r\n]*[^`\s][^`\r\n]*)`|\*\*|[\r\n]',
  );
  static const _strong = TextStyle(fontWeight: FontWeight.w800);

  static TextSpan? _read(String text) {
    final spans = <InlineSpan>[];
    var from = 0;
    int? stars;
    var before = 0;
    void plain(int end) {
      if (end > from) spans.add(TextSpan(text: text.substring(from, end)));
    }

    var marked = false;
    for (final sign in _sign.allMatches(text)) {
      if (sign[1] case final code?) {
        plain(sign.start);
        spans.add(CloudyCodeSpan(code));
        from = sign.end;
        marked = true;
      } else if (sign[0] == '**') {
        plain(sign.start);
        from = sign.end;
        if (stars != null && sign.start > stars) {
          final inside = text.substring(stars, sign.start);
          if (inside.trim() == inside) {
            final runs = spans.sublist(before + 1);
            spans
              ..removeRange(before, spans.length)
              ..add(TextSpan(style: _strong, children: runs));
            stars = null;
            marked = true;
            continue;
          }
        }
        // Leave the opener literal until a valid partner replaces it.
        before = spans.length;
        spans.add(const TextSpan(text: '**'));
        stars = sign.end;
      } else {
        stars = null;
      }
    }
    if (!marked) return null;
    plain(text.length);
    return TextSpan(children: spans);
  }
}

/// The card's inset and its optional close target. The target reaches the
/// edges of the card, past the inset of the title and the options.
class CloudyAskInset extends StatelessWidget {
  /// Insets [child], leaving the end of the first line to [onFold].
  const CloudyAskInset({
    required this.onFold,
    required this.label,
    required this.child,
    this.pages = false,
    super.key,
  });

  /// Whether the arrows stand over the title.
  final bool pages;

  /// Puts the request away without answering it.
  final VoidCallback? onFold;

  /// What the x says.
  final String label;

  /// The contents, with room for the target beside the title or arrows.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const hit = CloudyControls.hit;
    const inset = CloudySpace.nested;
    const name = CloudyType.name;
    final line = pages
        ? CloudyControls.inRow
        : MediaQuery.textScalerOf(context).scale(name.fontSize!) * name.height!;
    final before = inset + (pages ? 0 : 4);
    final extra = (hit - line) / 2 - before;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            inset,
            inset + (onFold != null && extra > 0 ? extra : 0),
            inset,
            inset,
          ),
          child: child,
        ),
        if (onFold != null)
          PositionedDirectional(
            top: extra < 0 ? -extra : 0,
            end: 0,
            child: CloudyPressable(
              onPressed: onFold,
              semanticLabel: label,
              groundInset: const EdgeInsets.all(CloudySpace.nested),
              child: SizedBox.square(
                dimension: hit,
                child: Center(
                  child: IconTheme(
                    data: IconThemeData(
                      size: 16,
                      color: CloudyTokens.of(context).palette.text2,
                    ),
                    child: const CloudyIcon(CloudyIcons.x),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The drawings of how an ask stands, for both cards.
abstract final class CloudyAskSigns {
  /// Its answer has been on its way for long, or nobody gave one in time.
  static const CloudyIcons late = CloudyIcons.clock;

  /// Answered somewhere else.
  static const CloudyIcons elsewhere = CloudyIcons.screen;

  /// Refused by the one who was asked.
  static const CloudyIcons denied = CloudyIcons.x;

  /// Something to look at before going on.
  static const CloudyIcons warning = CloudyIcons.warning;

  /// Only to be looked at.
  static const CloudyIcons viewOnly = CloudyIcons.lock;

  /// Somebody is still looking at what it can do.
  static const CloudyIcons judging = CloudyIcons.shield;
}

/// The tones of a card's buttons, on a card of [card].
class CloudyAskTones {
  /// The tones in [p].
  CloudyAskTones(this.p, this.card);

  /// The colours.
  final CloudyPalette p;

  /// The card's tone.
  final CloudyTone card;

  CloudyToneFills get _tile => CloudyToneFills.of(card, p, nested: true);

  /// A tile of the card.
  CloudyAskTone get tile =>
      (says: #tile, fill: _tile.rest, up: _tile.up, ink: p.text);

  /// The one that goes on.
  CloudyAskTone get main => (
    says: #main,
    fill: p.eye,
    up: cloudyOneUp(p.eye, p.inkOnEye, p),
    ink: p.inkOnEye,
  );

  /// One that cannot be pressed yet: no tile.
  CloudyAskTone get off => (
    says: #off,
    fill: _tile.rest.withValues(alpha: 0),
    up: null,
    ink: p.text4,
  );
}

/// A button of a card, as wide as its place. Its tone fades when it changes.
class CloudyAskButton extends StatelessWidget {
  /// Constructs the button.
  const CloudyAskButton({
    required this.tone,
    required this.onPressed,
    required this.semanticLabel,
    required this.child,
    super.key,
    this.corners = CloudyRadii.allNested,
  });

  /// Its colours.
  final CloudyAskTone tone;

  /// Runs on a press.
  final VoidCallback? onPressed;

  /// What a screen reader calls it.
  final String semanticLabel;

  /// Its corners.
  final BorderRadius corners;

  /// A word or a drawing, in [tone]'s ink.
  final Widget child;

  @override
  Widget build(BuildContext context) => CloudyAskTile(
    tone: tone,
    onPressed: onPressed,
    semanticLabel: semanticLabel,
    corners: corners,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: CloudyControls.button,
        minWidth: CloudyControls.button,
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: IconTheme(
          data: const IconThemeData(size: 16),
          child: DefaultTextStyle(
            style: CloudyType.row,
            textAlign: TextAlign.center,
            child: CloudyAskInk(color: tone.ink, says: tone.says, child: child),
          ),
        ),
      ),
    ),
  );
}

/// The words of a [CloudyAskButton].
class CloudyAskWord extends StatelessWidget {
  /// Draws [words].
  const CloudyAskWord(this.words, {super.key, this.maxLines = 1});

  /// What the button says.
  final String words;

  /// See [Text.maxLines].
  final int? maxLines;

  @override
  Widget build(BuildContext context) => CloudyLetters(
    style: CloudyType.row,
    child: Text(words, maxLines: maxLines),
  );
}

/// Stands [child] in the middle of the first line of a text in [beside], at
/// any text size.
class CloudyAskMark extends StatelessWidget {
  /// Places [child].
  const CloudyAskMark({required this.beside, required this.child, super.key});

  /// The text's style.
  final TextStyle beside;

  /// The drawing.
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height:
        MediaQuery.textScalerOf(context).scale(beside.fontSize!) *
        beside.height!,
    child: Center(widthFactor: 1, child: child),
  );
}

/// One line that says how things stand: a drawing, a strong word if there is
/// one, and the sentence.
class CloudyAskLine extends StatelessWidget {
  /// Constructs the line.
  const CloudyAskLine(
    this.words, {
    required this.icon,
    super.key,
    this.strong,
    this.color,
    this.loud = false,
  });

  /// The sentence.
  final String words;

  /// The drawing before it.
  final CloudyIcons icon;

  /// A word over it.
  final String? strong;

  /// The colour of the drawing and of [strong]; null is a quiet line.
  final Color? color;

  /// Whether the sentence takes [color] too.
  final bool loud;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        // Its words stand under those of a title or an answer above it.
        spacing: 10,
        children: [
          CloudyAskMark(
            beside: strong == null ? CloudyType.note : CloudyType.group,
            child: IconTheme(
              data: IconThemeData(color: color ?? p.text4, size: 16),
              child: CloudyIcon(icon),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (strong case final strong?)
                  Text(
                    strong,
                    style: CloudyType.group.copyWith(color: color ?? p.text2),
                  ),
                Text(
                  words,
                  style: CloudyType.note.copyWith(
                    color: loud ? color : p.text3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps a card from answering twice: one answer is out until the app says
/// how it stands now, or has said nothing for a moment. However soon the app
/// says it, the second half of a double tap is none.
class CloudyAskOnce {
  Timer? _out;
  Timer? _twice;

  /// Whether an answer is out.
  bool get out => _out != null || _twice != null;

  /// Runs [answer] unless one is out.
  void run(VoidCallback answer) {
    if (out) return;
    _out = Timer(CloudyMotion.steady, () => _out = null);
    _twice = Timer(kDoubleTapTimeout, () => _twice = null);
    answer();
  }

  /// The app has said how it stands.
  void told() {
    _out?.cancel();
    _out = null;
  }

  /// The card goes.
  void dispose() {
    told();
    _twice?.cancel();
    _twice = null;
  }
}

/// A quiet drawing that says how an ask stands, where a word would say no more.
/// A screen reader hears [says].
class CloudyAskSign extends StatelessWidget {
  /// Draws [icon].
  const CloudyAskSign(this.icon, {super.key, this.says});

  /// The drawing.
  final CloudyIcons icon;

  /// What a screen reader hears; null where something else has told it.
  final String? says;

  @override
  Widget build(BuildContext context) => Semantics(
    label: says,
    child: IconTheme(
      data: IconThemeData(
        color: CloudyTokens.of(context).palette.text4,
        size: 16,
      ),
      child: CloudyIcon(icon),
    ),
  );
}

/// Shows a thing while there is one: it unfolds when it comes, folds away with
/// its words on it, and another one takes its place where it stands.
class CloudyAskLast<T extends Object> extends StatefulWidget {
  /// Builds [builder] on [value], or on the last one when it is null.
  const CloudyAskLast({
    required this.value,
    required this.builder,
    super.key,
    this.swaps = true,
  });

  /// What there is now.
  final T? value;

  /// Whether another value is another thing to see. False for one that only
  /// builds the same thing anew.
  final bool swaps;

  /// Builds it; `now` is false for one that leaves.
  // Read by position at its call sites.
  // ignore: avoid_positional_boolean_parameters
  final Widget Function(BuildContext context, T value, bool now) builder;

  @override
  State<CloudyAskLast<T>> createState() => _CloudyAskLastState<T>();
}

class _CloudyAskLastState<T extends Object> extends State<CloudyAskLast<T>> {
  late T? _last = widget.value;

  // One that comes anew does not cross over with what was there long ago.
  int _come = 0;

  @override
  void didUpdateWidget(CloudyAskLast<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == null && widget.value != _last) _come++;
    _last = widget.value ?? _last;
  }

  @override
  Widget build(BuildContext context) => CloudyAskFold(
    open: widget.value != null,
    words: widget.swaps,
    child: switch (_last) {
      null => const SizedBox(width: double.infinity),
      final last when widget.swaps => CloudyAskSwap<T>(
        key: ValueKey(_come),
        value: last,
        builder: (context, value, now) =>
            widget.builder(context, value, now && widget.value != null),
      ),
      final last => widget.builder(context, last, widget.value != null),
    },
  );
}
