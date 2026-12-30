// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAttachmentTile: a file as it stands in the typing box and on a
// message. A picture shows itself, anything else its name. How far it has come
// is seen, not written: it is dim until it is there, and red when it will not
// come.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/composer_paint.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/flight.dart' show CloudyFlightFace;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;

/// How far a file has come.
enum CloudyAttachmentState {
  /// Being read off the phone: dim.
  arriving,

  /// On its way to the other side: it brightens with its share.
  loading,

  /// There.
  ready,

  /// It did not come; a press tries again.
  failed,

  /// It was there and is not any more; a press brings it once more.
  expired,

  /// It cannot go: too large, of a kind nobody takes.
  refused;

  /// Whether the file keeps its message from going.
  bool get blocks => this == failed || this == expired || this == refused;

  /// Whether another try can help.
  bool get retries => this == failed || this == expired;
}

/// What a screen reader says of a file after its name while it is not all
/// right: the eye has the red and the sign.
@immutable
class CloudyAttachmentWords {
  /// Constructs the words.
  const CloudyAttachmentWords({
    // PLACEHOLDER(copy)
    this.loading = 'Loading',
    // PLACEHOLDER(copy)
    this.failed = 'Not loaded',
    // PLACEHOLDER(copy)
    this.expired = 'Expired',
    // PLACEHOLDER(copy)
    this.refused = 'Cannot be sent',
    // PLACEHOLDER(copy)
    this.remove = 'Remove',
    // PLACEHOLDER(copy)
    this.retry = 'Try again',
  });

  /// Of one that is not there yet.
  final String loading;

  /// Of one that did not come.
  final String failed;

  /// Of one that was there and is not any more.
  final String expired;

  /// Of one that cannot go, where [CloudyAttachmentTile.reason] says no more.
  final String refused;

  /// The cross, before the file's name.
  final String remove;

  /// A press on one that did not come, before the file's name.
  final String retry;
}

/// A file or a picture.
///
/// ```dart
/// CloudyAttachmentTile(
///   key: ValueKey(file.id),
///   name: 'login-trace.txt',
///   note: '48 KB',
///   state: file.state,
///   share: file.sent / file.size,
///   onRemove: () => box.remove(file),
///   onRetry: () => box.load(file),
/// )
/// ```
///
/// On a message it is the same tile with no [onRemove], [extent] larger for a
/// picture, and [onPressed] to look at it.
class CloudyAttachmentTile extends StatelessWidget {
  /// A file called [name].
  const CloudyAttachmentTile({
    required this.name,
    super.key,
    this.picture,
    this.note,
    this.reason,
    this.icon = const CloudyIcon(CloudyIcons.file),
    this.state = CloudyAttachmentState.ready,
    this.share,
    this.extent = CloudyControls.attachment,
    this.onPressed,
    this.onRemove,
    this.onRetry,
    this.words = const CloudyAttachmentWords(),
  });

  /// Its name; a screen reader says it for a picture too. A long one loses its
  /// middle, never its ending.
  final String name;

  /// The picture itself, cut to a square: an `Image` with `BoxFit.cover`. Null
  /// shows [icon], [name] and [note].
  final Widget? picture;

  /// One short line under the name, whatever its [state]: its size.
  final String? note;

  /// Why it is not there, in a word or two: 'Too large'. It is written where
  /// there is no [note]; a screen reader hears it with the note. Null leaves it
  /// to the red and the sign, and speaks the [words] of its [state].
  final String? reason;

  /// What kind of file it is.
  final Widget icon;

  /// How far it has come.
  final CloudyAttachmentState state;

  /// How much of it has loaded, 0 to 1, while [CloudyAttachmentState.loading];
  /// null when nobody knows.
  final double? share;

  /// Its height, and the width of a picture.
  final double extent;

  /// Runs on a press: opens it.
  final VoidCallback? onPressed;

  /// Takes it out; null shows no cross.
  final VoidCallback? onRemove;

  /// Loads it again: a press on one that failed or has expired.
  final VoidCallback? onRetry;

  /// What a screen reader says of it: no state writes a word.
  final CloudyAttachmentWords words;

  // Dim enough to read as not there yet, and still to be recognised.
  static const double _dim = 0.45;

  // A picture that failed lets the red through.
  static const double _lost = 0.35;

  bool get _wrong => state.blocks;

  double get _bright => switch (state) {
    CloudyAttachmentState.arriving => 0,
    CloudyAttachmentState.loading => (share ?? 0).clamp(0.0, 1.0) * 0.6,
    _ => 1,
  };

  String? get _said => switch (state) {
    CloudyAttachmentState.arriving ||
    CloudyAttachmentState.loading => words.loading,
    CloudyAttachmentState.ready => null,
    CloudyAttachmentState.failed => reason ?? words.failed,
    CloudyAttachmentState.expired => reason ?? words.expired,
    CloudyAttachmentState.refused => reason ?? words.refused,
  };

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final retries = state.retries && onRetry != null;
    final press = retries ? onRetry : onPressed;
    final value = [if (picture == null) ?note, ?_said].join(', ');
    final fill = CloudyToneFills.of(
      _wrong ? CloudyTone.stopped : CloudyTone.plain,
      p,
      // On a light page the nested red is paler than a file that is all right.
      nested: !_wrong || Theme.of(context).brightness == Brightness.dark,
    );
    final corners = BorderRadius.circular(
      math.min(CloudyRadii.nested, extent / 2),
    );
    final face = CloudyToneFade(
      state: _wrong,
      tone: (fill: fill.rest, ink: p.text),
      corners: corners,
      inks: false,
      child: CloudyApart(
        child: picture == null
            ? _card(context, p)
            : _shown(context, p, corners),
      ),
    );
    final said = value.isEmpty ? null : value;
    final tile = press == null
        ? Semantics(
            container: true,
            image: picture != null,
            label: name,
            value: said,
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fill.rest,
                borderRadius: corners,
              ),
              child: face,
            ),
          )
        : CloudyPressable(
            onPressed: press,
            semanticLabel: retries ? '${words.retry} $name' : name,
            semanticValue: said,
            fill: fill.rest,
            pressedFill: fill.up,
            corners: corners,
            childCovers: picture != null,
            child: face,
          );
    final remove = onRemove;
    if (remove == null) return tile;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: CloudySpace.crossOver,
            end: CloudySpace.crossOver,
          ),
          child: CloudyFlightFace(child: tile),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: CloudyPressable(
            onPressed: remove,
            semanticLabel: '${words.remove} $name',
            fill: p.surface3,
            corners: CloudyRadii.allPill,
            child: const SizedBox.square(
              dimension: CloudyControls.cross,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(size: 10),
                  child: CloudyIcon(CloudyIcons.x, tone: CloudyIconTone.strong),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _shown(BuildContext context, CloudyPalette p, BorderRadius corners) =>
      SizedBox.square(
        dimension: extent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CloudyFollow(
              to: _wrong ? 0 : 1,
              moves: false,
              builder: (context, whole) => CloudyFadeBy(
                glide: whole,
                least: _lost,
                child: CloudyFollow(
                  to: _bright,
                  moves: false,
                  builder: (context, bright) => CloudyFadeBy(
                    glide: bright,
                    least: _dim,
                    child: ClipRRect(borderRadius: corners, child: picture),
                  ),
                ),
              ),
            ),
            Center(child: _sign(p)),
          ],
        ),
      );

  Widget _sign(CloudyPalette p) => CloudyDrawingPlace(switch (state) {
    CloudyAttachmentState.failed ||
    CloudyAttachmentState.expired => CloudyDrawing.again,
    CloudyAttachmentState.refused => CloudyDrawing.wrong,
    _ => null,
  }, color: p.dangerText);

  Widget _card(BuildContext context, CloudyPalette p) {
    const mark = _mark;
    final scaler = MediaQuery.textScalerOf(context);
    // Wider with the reader's text, so a name keeps about as many letters.
    const least = CloudyControls.attachmentCard;
    final width = scaler.scale(least).clamp(least, least * 1.6);
    const style = CloudyType.word;
    final shown = cloudyMiddleCut(
      name,
      style,
      width - 2 * CloudySpace.inset - mark - CloudySpace.beside,
      scaler,
    );
    return CloudyFollow(
      to: _bright,
      moves: false,
      builder: (context, bright) => CloudyFadeBy(
        glide: bright,
        least: 0.6,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: extent),
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CloudySpace.inset,
                vertical: CloudySpace.between,
              ),
              child: Row(
                spacing: CloudySpace.beside,
                children: [
                  SizedBox.square(
                    dimension: mark,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CloudyFollow(
                          to: _wrong ? 1 : 0,
                          moves: false,
                          builder: (context, gone) => CloudyFadeBy(
                            glide: gone,
                            leaving: true,
                            child: IconTheme(
                              data: IconThemeData(color: p.text3, size: 16),
                              child: icon,
                            ),
                          ),
                        ),
                        _sign(p),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // It reddens with its ground.
                        CloudyGlideBuilder(
                          to: _wrong ? 1 : 0,
                          moves: false,
                          builder: (context, red, _) => cloudyCopiesDrawn(
                            shown,
                            CloudyOwnWay(
                              shown,
                              maxLines: 1,
                              softWrap: false,
                              style: style.copyWith(
                                color: cloudyOklabLerp(
                                  p.text,
                                  p.dangerText,
                                  red.clamp(0, 1),
                                  p.declared,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (note ?? (_wrong ? reason : null) case final under?)
                          CloudySwap(
                            state: under,
                            inTurn: true,
                            focus: false,
                            child: CloudyOwnWay(
                              under,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CloudyType.note.copyWith(
                                color: _wrong ? p.dangerText : p.text4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The room of the icon on a file shown by its name.
const double _mark = 18;

/// How far from its start the words of a file shown by its name begin.
/// Internal.
const double cloudyCardWords = CloudySpace.inset + _mark + CloudySpace.beside;

/// [name] cut in its middle until it fits [width], so its ending stays. A sign
/// that would turn the ending round is written out.
String cloudyMiddleCut(
  String name,
  TextStyle style,
  double width,
  TextScaler scaler,
) {
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  );
  bool fits(String words) {
    painter
      ..text = TextSpan(text: words, style: style)
      ..layout();
    return painter.width <= width;
  }

  try {
    final whole = cloudyDrawnWords(name);
    if (fits(whole)) return whole;
    final letters = name.characters;
    String cut(int kept) {
      final end = math.min(kept ~/ 2 + 1, kept);
      return cloudyDrawnWords(
        '${letters.take(kept - end)}...'
        '${letters.skip(letters.length - end)}',
      );
    }

    var least = 1;
    var most = letters.length;
    while (least < most) {
      final kept = (least + most + 1) ~/ 2;
      fits(cut(kept)) ? least = kept : most = kept - 1;
    }
    return cut(least);
  } finally {
    painter.dispose();
  }
}
