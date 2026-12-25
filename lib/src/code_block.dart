// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyCodeBlock: code on the lowest tone. The code is the block: a line over
// it says which file it is, and only then; the sign that copies lies in the
// corner, over the end of the first line, and takes no room of its own.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/code_lines.dart';
import 'package:cloudy_xui/src/code_row.dart';
import 'package:cloudy_xui/src/code_words.dart';
import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show internal, listEquals;
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/widgets.dart';

/// Code as it is written: mono, in the colours of its language, which the block
/// reads off [language] or the ending of [fileName]. [onCopy] is the app's
/// clipboard write; the block shows how it went.
///
/// ```dart
/// CloudyCodeBlock(
///   code: 'cargo build --release',
///   fileName: 'web/deploy.sh',
///   onCopy: copyToClipboard,
/// )
/// ```
///
/// It is read in the order in which it runs: a sign in it that would turn its
/// line round is written out, as `<U+202E>`, and copied as the sign it is.
///
/// Code that grows at its end, as an answer writes it, lays out its last lines
/// only, and a file of thousands of lines comes in over several frames.
class CloudyCodeBlock extends StatefulWidget {
  /// Constructs a [CloudyCodeBlock].
  const CloudyCodeBlock({
    required this.code,
    super.key,
    this.fileName,
    this.language,
    this.onCopy,
    this.arriving = false,
    this.firstLine,
    this.marks,
    this.wraps,
  });

  /// The code text.
  final String code;

  /// The file's name or path, on a line over the code; a path too long for it
  /// is cut from its front. Without one the block is its code alone.
  final String? fileName;

  /// The language. Where the block knows it, the colours of the code say it,
  /// and a screen reader hears it where there is no [fileName]; the word of any
  /// other stands over the code.
  final String? language;

  /// The clipboard write, run once per press.
  ///
  /// The block awaits a returned future and shows the outcome for
  /// [CloudyMotion.copied]: a check, which a screen reader hears as `Copied`,
  /// when the write returns or completes normally; an error sign and
  /// `Couldn't copy` when it throws or completes with an error. That error goes
  /// to the developer log, never to `FlutterError.onError`; a write that
  /// catches its own error reads as copied. A press while a write is pending
  /// runs nothing. Null hides the copy sign.
  ///
  /// ```dart
  /// CloudyCodeBlock(
  ///   code: 'cargo build --release',
  ///   onCopy: () => Clipboard.setData(
  ///     const ClipboardData(text: 'cargo build --release'),
  ///   ),
  /// )
  /// ```
  final FutureOr<void> Function()? onCopy;

  /// Whether more of the code is still to come, as while an answer writes it.
  /// Half of it is no use to anybody, so the copy sign comes with the last
  /// line; its place is kept free until then.
  final bool arriving;

  /// The number of the code's first line: numbers stand beside the lines and
  /// stay there while the code scrolls sideways. Null draws none. A screen
  /// reader and a copy never get them.
  final int? firstLine;

  /// The stretches of [code] to colour, where the app has a highlighter of its
  /// own; an empty list leaves the code plain. Null finds them by itself in
  /// the languages `cloudyCodeMarks` knows, and code in any other is plain.
  final List<CloudyCodeMark>? marks;

  /// Whether a line too long for the block goes on below, from where it starts
  /// and behind a small mark; false scrolls the block sideways. Null wraps the
  /// code of a language it knows: any other text may be a drawing or a table,
  /// which only its own line ends keep whole.
  final bool? wraps;

  bool get _wraps => wraps ?? cloudyKnowsCode(language, fileName);

  // What agents write behind the three ticks when they mean no language.
  static const Set<String> _plain = {'', 'text', 'txt', 'plain', 'plaintext'};

  /// The word over the code: one nothing else in the block says.
  String? get _said => switch (language?.trim()) {
    final word?
        when !_plain.contains(word.toLowerCase()) &&
            !cloudyKnowsCode(word, null) =>
      word,
    _ => null,
  };

  bool get _headed => fileName != null || _said != null;

  /// Whether [other] shows the same block. Internal.
  @internal
  bool showsWhat(CloudyCodeBlock other) =>
      code == other.code && _around(other) && listEquals(marks, other.marks);

  // Whether all but the code itself is the same.
  bool _around(CloudyCodeBlock other) =>
      fileName == other.fileName &&
      language == other.language &&
      arriving == other.arriving &&
      firstLine == other.firstLine &&
      wraps == other.wraps &&
      (onCopy == null) == (other.onCopy == null);

  @override
  State<CloudyCodeBlock> createState() => _CloudyCodeBlockState();
}

class _CloudyCodeBlockState extends State<CloudyCodeBlock> {
  final CloudyCopyBeat _beat = CloudyCopyBeat(
    logName: 'cloudy_xui.CloudyCodeBlock',
  );

  /// Whether the copy sign was waited for, and so comes in.
  bool _waited = false;

  // Each part reads its colours and sizes where it draws them, so a rebuild
  // from above that shows the same code ends here, and code that grows builds
  // nothing but its lines.
  Widget? _built;
  Widget? _head;
  Widget? _copy;

  @override
  void didUpdateWidget(CloudyCodeBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showsWhat(oldWidget)) return;
    _built = null;
    if (widget._around(oldWidget)) return;
    _waited = _waited || oldWidget.arriving;
    _head = null;
    _copy = null;
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  void _press() {
    cloudySelectionTick(context);
    _beat.copy(widget.onCopy);
  }

  // A screen reader reads the block as one group: what it is, the copy sign,
  // then the code. Sort keys order siblings only, and one on a node that is no
  // boundary lands on the nearest ancestor's, so each part is a node of its
  // own.
  static Widget _read(double order, Widget child) =>
      Semantics(container: true, sortKey: OrdinalSortKey(order), child: child);

  Widget _build() {
    final CloudyCodeBlock(
      :code,
      :fileName,
      :language,
      :firstLine,
      _headed: headed,
      _wraps: wraps,
      _said: said,
    ) = widget;
    final copies = widget.onCopy != null;
    final side = wraps ? CloudySpace.inset : 0.0;
    final lines = _read(
      2,
      Padding(
        padding: EdgeInsets.fromLTRB(
          side,
          headed ? 0 : CloudySpace.inset,
          side,
          CloudySpace.inset,
        ),
        child: CloudyCodeLines(
          key: const ValueKey('cloudyCodeLines'),
          code: code,
          marks:
              widget.marks ??
              cloudyCodeMarks(code, language: language, fileName: fileName),
          firstLine: firstLine,
          wraps: wraps,
          kept: copies && !headed ? _CopySign.room : 0,
        ),
      ),
    );
    final word = language?.trim() ?? '';
    return Semantics(
      container: true,
      label: !headed && word.isNotEmpty ? word : null,
      child: CloudyCodeGround(
        goesOn: wraps ? null : Axis.horizontal,
        startStays: firstLine != null,
        child: Stack(
          // A finger may land on the sign from beside a low block.
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (headed)
                  _head ??= _read(
                    0,
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: copies ? _CopySign.room : 0,
                      ),
                      child: CloudyCodeHead(fileName: fileName, language: said),
                    ),
                  ),
                lines,
              ],
            ),
            if (copies && !widget.arriving)
              _copy ??= _CopySign(
                beat: _beat,
                onPressed: _press,
                headed: headed,
                covers: !headed && !wraps,
                comes: _waited,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _built ??= _build();
}

/// The sign that copies, in the block's corner: on the line of the file's name,
/// or on the first line of the code.
class _CopySign extends StatelessWidget {
  const _CopySign({
    required this.beat,
    required this.onPressed,
    required this.headed,
    required this.covers,
    required this.comes,
  });

  final CloudyCopyBeat beat;
  final VoidCallback onPressed;

  /// Whether a strip stands over the code.
  final bool headed;

  /// Whether code may run on under it.
  final bool covers;

  /// Whether it was waited for.
  final bool comes;

  /// What it needs at the end of the line it lies on.
  static const double room = CloudyControls.glyphInText + CloudySpace.beside;

  // What a press lights up, round the sign.
  static const double _look = 32;
  static const double _edge =
      CloudySpace.inset + (CloudyControls.glyphInText - _look) / 2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final line = cloudyCodeGrid(scaler).line;
    final middle = headed
        ? CloudyCodeHead.middle(scaler)
        : CloudySpace.inset + line / 2;
    // A block of one line is less high than a finger; the rest of its place
    // lies outside, where the package finds it.
    final high = headed
        ? math.max(CloudyControls.hit, middle + _look / 2)
        : 2 * middle;
    const far = CloudyControls.hit - _look - _edge;
    // The code reads left to right in any direction, so its end is the right.
    final atRight = !headed || Directionality.of(context) == TextDirection.ltr;
    final button = Semantics(
      container: true,
      sortKey: const OrdinalSortKey(1),
      child: ListenableBuilder(
        listenable: beat,
        builder: (context, _) => CloudyPressable(
          key: const ValueKey('cloudyCodeCopy'),
          onPressed: onPressed,
          semanticLabel: beat.label('Copy code'),
          pressedFill: p.surface1,
          corners: CloudyRadii.allCell,
          touchBand: EdgeInsets.fromLTRB(
            atRight ? far : _edge,
            middle - _look / 2,
            atRight ? _edge : far,
            high - middle - _look / 2,
          ),
          child: SizedBox.square(
            dimension: _look,
            child: Center(
              child: IconTheme(
                data: IconThemeData(
                  color: p.text3,
                  size: CloudyControls.glyphInText,
                ),
                child: CloudyCopyGlyph(state: beat.state),
              ),
            ),
          ),
        ),
      ),
    );
    return Positioned(
      top: 0,
      left: atRight ? null : 0,
      right: atRight ? 0 : null,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topRight,
        children: [
          if (covers)
            Padding(
              padding: const EdgeInsets.only(top: CloudySpace.inset),
              child: SizedBox(
                width: CloudySpace.inset + room,
                height: line,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [p.well.withValues(alpha: 0), p.well],
                      stops: const [
                        0,
                        CloudySpace.beside / 2 / (CloudySpace.inset + room),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (comes)
            CloudyPosed(from: 0, to: 1, at: _coming, child: button)
          else
            button,
        ],
      ),
    );
  }

  static CloudyStand _coming(double t) =>
      (opacity: t.clamp(0, 1), scale: 0.6 + 0.4 * t, turn: 0);
}
