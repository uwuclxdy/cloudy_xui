// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyJumpRow: the way back to the end of a chat, as a row its foot grows.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/chat_view.dart';
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/foot.dart' show CloudyFootBlock;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The row that is there while the reader is away from the end of the chat,
/// and says what waits there.
///
/// ```dart
/// CloudyScreen(
///   body: (context, padding) => CloudyChatView(
///     controller: chat,
///     padding: padding,
///     itemCount: messages.length,
///     idAt: (i) => messages[i].id,
///     itemBuilder: (context, i) => messageRow(messages[i]),
///   ),
///   foot: CloudyJumpRow(controller: chat, child: const MessageBox()),
/// )
/// ```
///
/// With a [child], the typing box, the two are one block and the row grows out
/// of the box's upper edge; alone it is a block of its own. The chat keeps its
/// place while it comes and goes.
class CloudyJumpRow extends StatefulWidget {
  /// The way back to the end of [controller]'s chat.
  const CloudyJumpRow({
    required this.controller,
    super.key,
    this.label,
    this.mark,
    this.onPressed,
    // PLACEHOLDER(copy)
    this.toEnd = 'To the end',
    // PLACEHOLDER(copy)
    this.newBelow = 'New below',
    this.child,
  });

  /// The chat's controller.
  final CloudyChatController controller;

  /// What it says while something else matters more than the way: "Needs you".
  /// Null says [toEnd].
  final String? label;

  /// A small drawing before its words.
  final Widget? mark;

  /// Runs on a press; null goes to the end.
  final VoidCallback? onPressed;

  /// Its words. Something new there shows as a dot, and lights the arrow.
  final String toEnd;

  /// What a screen reader says instead with something new there.
  final String newBelow;

  /// What it stands on: a `CloudyBlockRow`, or a widget that builds one.
  final Widget? child;

  @override
  State<CloudyJumpRow> createState() => _CloudyJumpRowState();
}

class _CloudyJumpRowState extends State<CloudyJumpRow> {
  late bool _away = !widget.controller.atEnd;
  late bool _new = widget.controller.newBelow;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_hear);
  }

  @override
  void didUpdateWidget(CloudyJumpRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_hear);
    widget.controller.addListener(_hear);
    _away = !widget.controller.atEnd;
    _new = widget.controller.newBelow;
  }

  // On its way out the row keeps the words it had.
  void _hear() {
    final CloudyChatController(:atEnd, :newBelow) = widget.controller;
    if (_away == !atEnd && (_new == newBelow || atEnd)) return;
    setState(() {
      _away = !atEnd;
      if (_away) _new = newBelow;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_hear);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final words = widget.label ?? widget.toEnd;
    final child = widget.child;
    final tone = CloudyGround.maybeOf(context)?.tone ?? CloudyTone.plain;
    final row = CloudyBlockRow.pressable(
      onPressed: widget.onPressed ?? widget.controller.toEnd,
      semanticLabel: widget.label ?? (_new ? widget.newBelow : words),
      minHeight: CloudyControls.button,
      padding: const EdgeInsetsDirectional.fromSTEB(
        CloudySpace.inset,
        CloudySpace.between,
        CloudySpace.text,
        CloudySpace.between,
      ),
      child: Row(
        children: [
          CloudySwap(
            room: CloudySwapRoom.widens,
            inTurn: true,
            child: switch (widget.mark) {
              null => null,
              final mark => Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: CloudySpace.between,
                ),
                child: mark,
              ),
            },
          ),
          Expanded(
            child: CloudySwap(
              room: CloudySwapRoom.glides,
              inTurn: true,
              state: words,
              focus: false,
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.word.copyWith(color: p.text),
              ),
            ),
          ),
          const SizedBox(width: CloudySpace.between),
          CloudyPresence(
            here: _new,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.accent,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 7),
            ),
          ),
          const SizedBox(width: CloudySpace.nested),
          CloudyGlideBuilder(
            to: _new ? 1 : 0,
            moves: false,
            builder: (context, lit, _) => IconTheme(
              data: IconThemeData(
                color: cloudyOklabLerp(
                  p.text3,
                  p.accentText,
                  lit.clamp(0, 1),
                  p.declared,
                ),
                size: 14,
              ),
              child: const CloudyIcon(CloudyIcons.arrowDown),
            ),
          ),
        ],
      ),
    );
    if (child == null) {
      return _veiled(
        p,
        CloudySwap(
          room: CloudySwapRoom.glides,
          alignment: Alignment.bottomCenter,
          child: _away ? CloudyBlock(children: [row]) : null,
        ),
      );
    }
    // The block's corners are the clip's, so they stay round while the row
    // grows between them.
    return _veiled(
      p,
      _Block(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CloudySwap(
              room: CloudySwapRoom.glides,
              child: _away
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: CloudySpace.cut),
                      child: CloudySlot(
                        tone: tone,
                        nested: false,
                        first: false,
                        last: false,
                        child: row,
                      ),
                    )
                  : null,
            ),
            CloudySlot(
              tone: tone,
              nested: false,
              first: false,
              last: false,
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  // Away from the end the page goes on under the row, which would cut a line of
  // it in two: that line fades out over the row instead.
  Widget _veiled(CloudyPalette p, Widget child) => CloudyGlideBuilder(
    to: _away ? 1 : 0,
    moves: false,
    builder: (context, shows, child) =>
        CustomPaint(painter: _Veil(p.bg, shows.clamp(0, 1)), child: child),
    child: child,
  );
}

class _Veil extends CustomPainter {
  const _Veil(this.color, this.shows);

  final Color color;
  final double shows;

  // A line of reading text and the space under it.
  static const double _high = 32;

  @override
  void paint(Canvas canvas, Size size) {
    if (shows == 0 || size.isEmpty) return;
    final at = Rect.fromLTRB(
      -CloudySpace.edge,
      -_high,
      size.width + CloudySpace.edge,
      0,
    );
    canvas.drawRect(
      at,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            color.withValues(alpha: shows),
            color.withValues(alpha: 0.8 * shows),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.4, 1],
        ).createShader(at),
    );
  }

  @override
  bool shouldRepaint(_Veil oldDelegate) =>
      oldDelegate.color != color || oldDelegate.shows != shows;
}

/// The block of the row and what it stands on. It says its outline, so what is
/// laid round the typing box goes round the row too.
class _Block extends SingleChildRenderObjectWidget {
  const _Block({required super.child});

  @override
  _RenderBlock createRenderObject(BuildContext context) => _RenderBlock();
}

class _RenderBlock extends RenderClipRRect implements CloudyFootBlock {
  _RenderBlock() : super(borderRadius: CloudyRadii.allBlock);

  // The row and what is under it have a gap between them.
  @override
  bool get drawsGround => false;

  final Set<VoidCallback> _looks = {};

  @override
  void follow(VoidCallback look) => _looks.add(look);

  @override
  void unfollow(VoidCallback look) => _looks.remove(look);

  @override
  void performLayout() {
    super.performLayout();
    for (final look in _looks) {
      look();
    }
  }

  @override
  RRect outlineFrom(RenderBox part) => CloudyRadii.allBlock
      .toRRect(Offset.zero & size)
      .shift(
        -MatrixUtils.transformPoint(part.getTransformTo(this), Offset.zero),
      );
}
