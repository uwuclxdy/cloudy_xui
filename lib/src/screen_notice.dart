// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyScreenNotice: the one line under a page's head that says what the page
// shows is not from now.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One quiet line for `CloudyScreen(notice:)`: when what the page shows is
/// from, or that nothing new can come.
///
/// ```dart
/// CloudyScreen(
///   head: const CloudyTopBar(title: 'Chats'),
///   notice: online
///       ? null
///       : CloudyScreenNotice(
///           'No connection. This is from 14:02.',
///           lost: true,
///           onRetry: connect,
///         ),
///   body: chats,
/// )
/// ```
///
/// Its mark stands over the marks of the rows under it and its words over
/// their text. A screen reader says it when it comes and when its words change.
class CloudyScreenNotice extends StatelessWidget {
  /// A line of [words].
  const CloudyScreenNotice(
    this.words, {
    super.key,
    this.lost = false,
    this.onRetry,
    this.retryLabel = 'Try again', // PLACEHOLDER(copy)
  });

  /// What it says, in one sentence or two short ones.
  final String words;

  /// Whether the connection is gone: it then says so in the warning's colour.
  /// Without it the page is only behind.
  final bool lost;

  /// Tries to catch up; null draws no button and leaves its room free.
  final VoidCallback? onRetry;

  /// What a screen reader calls that button.
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final ink = lost ? p.warning : p.text4;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CloudyControls.button),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: CloudySpace.text,
          end: CloudySpace.loose,
          top: CloudySpace.nested,
          bottom: CloudySpace.nested,
        ),
        child: Row(
          children: [
            _Mark(lost: lost, behind: p.text4, gone: p.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: CloudySwap(
                  state: (cloudyWords(words), lost),
                  focus: false,
                  inTurn: true,
                  alignment: AlignmentDirectional.centerStart,
                  child: CloudyBalancedText(
                    child: Text(
                      words,
                      style: CloudyType.note.copyWith(color: ink),
                    ),
                  ),
                ),
              ),
            ),
            // The button's room is there without it: it comes and goes, and
            // neither the words nor the page under them move for it.
            SizedBox(
              width: CloudyControls.hit,
              height: CloudyControls.button,
              child: CloudySwap(
                inTurn: true,
                child: onRetry == null
                    ? null
                    : CloudyPressable(
                        onPressed: onRetry,
                        semanticLabel: retryLabel,
                        groundInset: const EdgeInsets.symmetric(
                          horizontal: CloudySpace.loose,
                        ),
                        child: const Center(
                          child: CloudyIcon(
                            CloudyIcons.refresh,
                            size: CloudyIconSize.text,
                            tone: CloudyIconTone.quiet,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A full dot while the page is only behind, an empty ring once the connection
/// is gone. It empties and fills in place.
class _Mark extends StatefulWidget {
  const _Mark({required this.lost, required this.behind, required this.gone});

  final bool lost;
  final Color behind;
  final Color gone;

  @override
  State<_Mark> createState() => _MarkState();
}

class _MarkState extends State<_Mark> with SingleTickerProviderStateMixin {
  late final CloudyGlide _lost = CloudyGlide(
    vsync: this,
    value: widget.lost ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Mark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lost == widget.lost) return;
    _lost.go(context, widget.lost ? 1 : 0, moves: false);
  }

  @override
  void dispose() {
    _lost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(20),
    painter: _MarkPainter(_lost, widget.behind, widget.gone),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.lost, this.behind, this.gone) : super(repaint: lost);

  final CloudyGlide lost;
  final Color behind;
  final Color gone;

  static const double _radius = 4.5;
  static const double _line = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final share = lost.value.clamp(0.0, 1.0);
    final at = size.center(Offset.zero);
    final ink = Color.lerp(behind, gone, share)!;
    canvas
      ..drawCircle(
        at,
        _radius - _line / 2,
        Paint()..color = ink.withValues(alpha: ink.a * (1 - share)),
      )
      ..drawCircle(
        at,
        _radius - _line / 2,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = _line,
      );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.lost != lost ||
      oldDelegate.behind != behind ||
      oldDelegate.gone != gone;
}
