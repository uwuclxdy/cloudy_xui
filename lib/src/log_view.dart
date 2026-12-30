// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyLogView: what a program wrote, on the tone code lies on. Its lines wrap
// instead of widening the page, and past its height it scrolls inside itself.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/code_lines.dart';
import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// A program's output. The text keeps its own line breaks and wraps where a
/// line is longer than the box; past 480 the box scrolls. A [head] names it
/// the way a code block's strip does.
///
/// ```dart
/// CloudyLogView(
///   head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
///   text: '14:02:08 build 4812 queued\n14:02:09 build started',
/// )
/// ```
class CloudyLogView extends StatefulWidget {
  /// Constructs a [CloudyLogView].
  const CloudyLogView({
    required this.text,
    super.key,
    this.scrollFade = true,
    this.head,
    this.whole = false,
  });

  /// Whether all lines stand there, however many they are, instead of
  /// scrolling past 480. For a log inside something that scrolls or shortens
  /// it by itself, as the details of a step do: a finger on it then moves the
  /// page, and its last lines are where it ends.
  final bool whole;

  /// The terminal output, lines separated by `\n`.
  final String text;

  /// Whether the box shows that there is more: an end with more behind it is
  /// cut off square, one that ends is round. False gives no cue.
  final bool scrollFade;

  /// The strip on top; the lines go under it and stop at their height without
  /// it.
  final CloudyCodeHead? head;

  @override
  State<CloudyLogView> createState() => _CloudyLogViewState();
}

class _CloudyLogViewState extends State<CloudyLogView> {
  // The most room the lines take before they scroll.
  static const double _maxHeight = 480;

  // Carries the scroller and its place when a head comes or goes.
  final GlobalKey _lines = GlobalKey();
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CloudyLogView(:head, :text) = widget;
    final whole = CloudyPreview.maybeOf(context) != null || widget.whole;
    final shows = widget.scrollFade && !whole;
    final padding = EdgeInsets.fromLTRB(
      CloudySpace.inset,
      head == null ? CloudySpace.inset : 0,
      CloudySpace.inset,
      CloudySpace.inset,
    );
    final lines = SizedBox(
      width: double.infinity,
      child: CloudyCodeLines(code: text, wraps: true),
    );
    final log = whole
        ? Padding(padding: padding, child: lines)
        : ConstrainedBox(
            key: const ValueKey('cloudyLogView'),
            constraints: const BoxConstraints(maxHeight: _maxHeight),
            child: CloudyListEnds(
              ends: CloudyEnds.none,
              child: SingleChildScrollView(
                key: _lines,
                controller: _scroll,
                padding: padding,
                child: lines,
              ),
            ),
          );
    return CloudyCodeGround(
      clips: true,
      goesOn: shows ? Axis.vertical : null,
      startStays: head != null,
      child: head == null
          ? log
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                Flexible(
                  child: CustomPaint(
                    foregroundPainter: shows
                        ? _Seam(
                            _scroll,
                            CloudyGround.under(
                              context,
                              CloudyTokens.of(context).palette,
                            ),
                          )
                        : null,
                    child: log,
                  ),
                ),
              ],
            ),
    );
  }
}

/// The cut between the strip and the lines that go under it: it opens as they
/// do, in the tone of what the box lies on.
class _Seam extends CustomPainter {
  _Seam(this.scroll, this.tone) : super(repaint: scroll);

  final ScrollController scroll;
  final Color tone;

  @override
  void paint(Canvas canvas, Size size) {
    final gone = scroll.hasClients ? scroll.offset : 0.0;
    if (gone <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, math.min(gone, CloudySpace.cut)),
      Paint()..color = tone,
    );
  }

  @override
  bool shouldRepaint(_Seam oldDelegate) =>
      scroll != oldDelegate.scroll || tone != oldDelegate.tone;
}
