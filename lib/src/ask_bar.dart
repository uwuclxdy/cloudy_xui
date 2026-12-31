// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Keep the same constructor spelling as the other cards.
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_parts.dart';
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/foot.dart' show CloudyFootPlace;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// A folded request above a typing box. Put this inside a `CloudyJumpRow`
/// when the chat has one. Give it a title in the same build that folds the
/// card, and clear the title when the card opens again.
class CloudyAskBar extends StatefulWidget {
  /// Wraps [child] even when there is no request to show.
  const CloudyAskBar({
    required this.child,
    required this.onOpen,
    super.key,
    this.title,
    this.icon,
    this.others = 0,
    this.tone = CloudyTone.needsYou,
    this.marks = false,
    this.words = const CloudyAskWords(),
  }) : assert(others >= 0, 'The number of other requests cannot be negative.');

  /// The typing box.
  final Widget child;

  /// The first request waiting, or null for the box alone.
  final String? title;

  /// Opens that request in the chat.
  final VoidCallback onOpen;

  /// The drawing before the title, as in the card.
  final Widget? icon;

  /// How many more requests wait.
  final int others;

  /// Use [CloudyTone.stopped] for a request that cannot be undone.
  final CloudyTone tone;

  /// Reads code and emphasis in a question. Leave false for permissions.
  final bool marks;

  /// How the count is read out.
  final CloudyAskWords words;

  @override
  State<CloudyAskBar> createState() => _CloudyAskBarState();
}

class _CloudyAskBarState extends State<CloudyAskBar> {
  // Keep only the departing row, never the box or the app's callback.
  _Request? _last;

  @override
  Widget build(BuildContext context) {
    final slot = context.dependOnInheritedWidgetOfExactType<CloudySlot>(
      aspect: CloudySlot.draws,
    );
    final title = widget.title;
    if (title != null) {
      _last = _Request(
        title: title,
        icon: widget.icon,
        tone: widget.tone,
        others: widget.others,
        marks: widget.marks,
        words: widget.words,
      );
    }
    final shown = title != null;
    final request = _last;
    return ClipRRect(
      borderRadius:
          slot?.tone != null || CloudyFootPlace.blockAt(context) != null
          ? BorderRadius.zero
          : CloudyRadii.allBlock,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CloudyGlideBuilder(
            to: shown ? 1 : 0,
            moves: false,
            builder: (context, way, child) {
              // Keep the row until the card has faded back in.
              if (cloudyReduceMotion(context)) {
                return shown || way > 0 ? child! : const SizedBox.shrink();
              }
              if (way <= 0) return const SizedBox.shrink();
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: way.clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: request == null
                ? null
                : ExcludeFocus(
                    excluding: !shown,
                    child: ExcludeSemantics(
                      excluding: !shown,
                      child: IgnorePointer(
                        ignoring: !shown,
                        child: request.row(
                          widget.onOpen,
                          first: slot?.first ?? true,
                        ),
                      ),
                    ),
                  ),
          ),
          CloudySlot(
            tone: slot?.tone ?? CloudyTone.plain,
            nested: false,
            first: false,
            last: false,
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _Request {
  _Request({
    required this.title,
    required this.icon,
    required this.tone,
    required this.others,
    required this.marks,
    required this.words,
  });

  final String title;
  final Widget? icon;
  final CloudyTone tone;
  final int others;
  final bool marks;
  final CloudyAskWords words;

  late final _text = CloudyAskText(title, marks: marks);

  Widget row(VoidCallback onOpen, {required bool first}) => CloudySlot(
    tone: tone,
    nested: false,
    first: first,
    last: false,
    child: CloudyBlockRow.pressable(
      onPressed: onOpen,
      drawsIn: false,
      semanticLabel: others == 0
          ? _text.spoken
          : '${_text.spoken}, ${words.others(others)}',
      child: Builder(
        builder: (context) {
          final p = CloudyTokens.of(context).palette;
          return IconTheme(
            data: IconThemeData(size: 16, color: p.text2),
            child: CloudyPair(
              top: true,
              gap: 0,
              text: CloudySwap(
                state: (title, marks),
                room: CloudySwapRoom.glides,
                inTurn: true,
                alignment: AlignmentDirectional.topStart,
                focus: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (icon case final icon?) ...[
                      CloudyAskMark(beside: CloudyType.name, child: icon),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: DefaultTextStyle.merge(
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        child: _text.draw(
                          CloudyType.name.copyWith(color: p.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              end: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CloudySwap(
                    state: others,
                    room: CloudySwapRoom.widens,
                    focus: false,
                    child: others == 0
                        ? null
                        : Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: CloudySpace.between,
                            ),
                            child: CloudyTag('+$others'),
                          ),
                  ),
                  const SizedBox(width: CloudySpace.inset),
                  const CloudyAskMark(
                    beside: CloudyType.name,
                    child: CloudyIcon(CloudyIcons.chevronUp),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
