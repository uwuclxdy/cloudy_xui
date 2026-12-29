// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDownloadRow: something to load onto the phone, with the one button that
// loads it, holds it and takes it away. The button's rim says how much is
// there.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/composer_paint.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/widgets.dart';

/// How far a download is.
enum CloudyDownloadState {
  /// Not on the phone.
  none,

  /// Coming.
  loading,

  /// Held half way; what is there stays.
  paused,

  /// Stopped by a fault.
  failed,

  /// On the phone.
  ready,
}

/// What a screen reader calls the button of a [CloudyDownloadRow] in each
/// state, before the name of what it loads.
@immutable
class CloudyDownloadWords {
  /// Constructs the words.
  const CloudyDownloadWords({
    // PLACEHOLDER(copy)
    this.load = 'Download',
    // PLACEHOLDER(copy)
    this.pause = 'Pause',
    // PLACEHOLDER(copy)
    this.resume = 'Resume',
    // PLACEHOLDER(copy)
    this.retry = 'Try again',
    // PLACEHOLDER(copy)
    this.delete = 'Delete',
  });

  /// Loads it.
  final String load;

  /// Holds it.
  final String pause;

  /// Goes on.
  final String resume;

  /// Loads it after a fault.
  final String retry;

  /// Takes it off the phone.
  final String delete;
}

// The rim's corner, in px: the button's nested corner less the cut it stands
// in.
const double _rimCorner = 12;

/// The rim that fills round a button of [CloudyControls.button] while something
/// loads. It stands inside the button's edge, clear of what is beside it.
/// Internal.
class CloudyLoadRim extends StatelessWidget {
  /// The rim round [child].
  const CloudyLoadRim({
    required this.share,
    required this.whole,
    required this.wrong,
    required this.child,
    super.key,
  });

  /// How much is there, 0 to 1; null for no rim.
  final double? share;

  /// Whether all of it is: the rim fills as it goes.
  final bool whole;

  /// Whether it stopped by a fault.
  final bool wrong;

  /// The button.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.cut),
              child: CloudyRim(
                share: share,
                whole: whole,
                line: wrong ? p.dangerText : p.accent,
                track: p.surface3,
                corners: const BorderRadius.all(Radius.circular(_rimCorner)),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A [CloudyDownloadRow] in the list a typing box grows into: its button stands
/// over the box's arrow. What the person waits for ends in a check there; the
/// bin is for the app's settings. Internal.
class CloudyShelfDownloadRow extends CloudyDownloadRow {
  /// The same as [row].
  CloudyShelfDownloadRow(CloudyDownloadRow row)
    : super(
        key: row.key,
        name: row.name,
        size: row.size,
        note: row.note,
        reason: row.reason,
        state: row.state,
        share: row.share,
        onLoad: row.onLoad,
        onPause: row.onPause,
        words: row.words,
      );

  @override
  double get _end => 0;
}

/// A model, a map, a file: something large that the person loads on purpose.
///
/// ```dart
/// CloudyBlock(
///   children: [
///     CloudyDownloadRow(
///       name: 'Accurate',
///       size: '317 MB',
///       note: 'Fewer wrong words',
///       state: model.state,
///       share: model.share,
///       onLoad: model.load,
///       onPause: model.pause,
///       onDelete: () => confirmDelete(model),
///     ),
///   ],
/// )
/// ```
class CloudyDownloadRow extends StatelessWidget {
  /// The row of [name].
  const CloudyDownloadRow({
    required this.name,
    required this.state,
    super.key,
    this.size,
    this.note,
    this.reason,
    this.share,
    this.onLoad,
    this.onPause,
    this.onDelete,
    this.words = const CloudyDownloadWords(),
  });

  /// What it is.
  final String name;

  /// How far it is.
  final CloudyDownloadState state;

  /// How large it is, beside the name.
  final String? size;

  /// What it is good for, under the name.
  final String? note;

  /// Why it stopped, in place of [note] while [CloudyDownloadState.failed].
  final String? reason;

  /// How much of it is there, 0 to 1, while it loads, while it is held and when
  /// it stopped.
  final double? share;

  /// Loads it, from the start, from where it was held or after a fault.
  final VoidCallback? onLoad;

  /// Holds it.
  final VoidCallback? onPause;

  /// Takes it off the phone; null shows a plain check once it is there.
  final VoidCallback? onDelete;

  /// What a screen reader calls the button.
  final CloudyDownloadWords words;

  bool get _failed => state == CloudyDownloadState.failed;

  // How far its button stands off its end.
  double get _end => CloudySpace.nested;

  (CloudyDrawing, String, VoidCallback?) get _deed => switch (state) {
    CloudyDownloadState.none => (CloudyDrawing.load, words.load, onLoad),
    CloudyDownloadState.loading => (CloudyDrawing.pause, words.pause, onPause),
    CloudyDownloadState.paused => (CloudyDrawing.load, words.resume, onLoad),
    CloudyDownloadState.failed => (CloudyDrawing.again, words.retry, onLoad),
    CloudyDownloadState.ready when onDelete == null => (
      CloudyDrawing.done,
      '',
      null,
    ),
    CloudyDownloadState.ready => (
      CloudyDrawing.discard,
      words.delete,
      onDelete,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final drawn = cloudyDrawnWords(name);
    final under = _failed ? reason ?? note : note;
    final (drawing, word, press) = _deed;
    final partly =
        state == CloudyDownloadState.loading ||
        state == CloudyDownloadState.paused;
    // What stopped it is red as a whole: the reason, the rim as far as it came
    // and the arrow that tries again.
    final wrong = _failed && share != null;
    final row = CloudyBlockRow(
      minHeight: CloudyControls.rowNoted,
      padding: EdgeInsetsDirectional.fromSTEB(
        CloudySpace.inset,
        CloudySpace.between,
        _end,
        CloudySpace.between,
      ).resolve(Directionality.of(context)),
      child: Row(
        spacing: CloudySpace.beside,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                cloudyCopiesDrawn(
                  drawn,
                  Text.rich(
                    TextSpan(
                      text: drawn,
                      children: [
                        if (size case final size?)
                          TextSpan(
                            text: '  $size',
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                      ],
                    ),
                    style: CloudyType.row.copyWith(color: p.text),
                  ),
                ),
                CloudySwap(
                  room: CloudySwapRoom.glides,
                  inTurn: true,
                  child: under == null
                      ? null
                      : CloudyOwnWay(
                          key: ValueKey<(bool, String)>((_failed, under)),
                          under,
                          style: CloudyType.note.copyWith(
                            color: _failed && reason != null
                                ? p.dangerText
                                : p.text4,
                          ),
                        ),
                ),
              ],
            ),
          ),
          Semantics(
            container: true,
            child: CloudyLoadRim(
              share: partly || wrong ? share ?? 0 : null,
              whole: state == CloudyDownloadState.ready,
              wrong: wrong,
              child: _button(p, drawing, word, press),
            ),
          ),
        ],
      ),
    );
    return CloudyApart(child: row);
  }

  Widget _button(
    CloudyPalette p,
    CloudyDrawing drawing,
    String word,
    VoidCallback? press,
  ) => CloudyPressable(
    onPressed: press,
    semanticLabel: '$word $name'.trim(),
    semanticValue: switch (state) {
      CloudyDownloadState.loading || CloudyDownloadState.paused
          when share != null =>
        '${(share! * 100).round()}%',
      _ => null,
    },
    child: SizedBox.square(
      dimension: CloudyControls.button,
      child: Center(
        child: CloudyDrawingPlace(
          drawing,
          color: _failed ? p.dangerText : p.text2,
        ),
      ),
    ),
  );
}
