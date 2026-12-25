// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDisclosure: a heading that opens and shuts what lies under it, on the
// package's fold. In a block it is one row of it: the heading and the room
// share the row's ground.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/group.dart' show CloudyMark;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:material_ui/material_ui.dart';

/// A heading over something that is not always needed: a tap opens it in its
/// place and shuts it again.
///
/// ```dart
/// CloudyDisclosure(
///   title: 'Ended jobs',
///   initiallyOpen: _showsEnded,
///   onChanged: (open) => _showsEnded = open,
///   child: EndedJobs(jobs),
/// )
/// ```
///
/// It keeps its own state, starting at [initiallyOpen], and tells [onChanged]
/// of every change; an app that keeps the last state hands it back as
/// [initiallyOpen]. A room with no heading, or with one of the app's own, is a
/// `CloudyFold`, which this one builds on: see there for how it behaves in a
/// list.
///
/// It stands in a `CloudyBlock` or a `CloudyGroup` as one of its rows, or
/// straight in a list.
class CloudyDisclosure extends StatefulWidget {
  /// A heading named [title] over [child].
  const CloudyDisclosure({
    required this.title,
    required this.child,
    super.key,
    this.leading,
    this.value,
    this.trailing,
    this.initiallyOpen = true,
    this.onChanged,
    this.flush = false,
    this.focusNode,
    this.autofocus = false,
  });

  /// The heading, sentence case.
  final String title;

  /// A mark or an icon before the heading.
  final Widget? leading;

  /// A count or a word before the arrow. When it changes, the figures change
  /// in their place.
  final String? value;

  /// Something small before the arrow, after [value]: a tag, a mark. A screen
  /// reader does not hear it, so what matters in it belongs in [title] too.
  final Widget? trailing;

  /// What the heading opens, set in the package's reading text. It is built
  /// when it first opens and keeps its state while shut.
  final Widget child;

  /// Whether it starts open.
  final bool initiallyOpen;

  /// Hears each change a person makes, with whether it is open now.
  final ValueChanged<bool>? onChanged;

  /// Whether [child] runs to the disclosure's own side edges, for rows and
  /// blocks that inset themselves.
  final bool flush;

  /// The heading's focus node; it makes its own when null.
  final FocusNode? focusNode;

  /// Whether the heading takes focus when it appears.
  final bool autofocus;

  @override
  State<CloudyDisclosure> createState() => _CloudyDisclosureState();
}

class _CloudyDisclosureState extends State<CloudyDisclosure>
    with TickerProviderStateMixin {
  late bool _open = widget.initiallyOpen;
  FocusNode? _own;
  final FocusNode _inside = FocusNode(
    debugLabel: 'CloudyDisclosure body',
    skipTraversal: true,
    canRequestFocus: false,
  );

  FocusNode get _heading => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void dispose() {
    _own?.dispose();
    _inside.dispose();
    super.dispose();
  }

  void _toggle() {
    // Focus never stays in a room that is gone.
    if (_open && _inside.hasFocus) _heading.requestFocus();
    CloudyOpenedByHand.tell(context);
    setState(() => _open = !_open);
    widget.onChanged?.call(_open);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final leading = widget.leading;
    return CloudyBlockRow(
      minHeight: 0,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CloudyBlockRow.pressable(
            onPressed: _toggle,
            focusNode: _heading,
            autofocus: widget.autofocus,
            expanded: _open,
            semanticLabel: [widget.title, ?widget.value].join(', '),
            child: Row(
              spacing: CloudySpace.beside,
              children: [
                if (leading != null) CloudyMark(child: leading),
                Expanded(
                  child: Text(
                    widget.title,
                    style: CloudyType.row.copyWith(color: p.text),
                  ),
                ),
                if (widget.value case final value?)
                  CloudyWords(
                    value,
                    vsync: this,
                    keeps: AlignmentDirectional.centerEnd,
                    style: CloudyType.note.copyWith(
                      color: p.text4,
                      fontFeatures: CloudyType.tnum,
                    ),
                  ),
                if (widget.trailing case final trailing?)
                  DefaultTextStyle.merge(
                    style: CloudyType.note.copyWith(color: p.text4),
                    child: trailing,
                  ),
                CloudyTurning(
                  turned: _open,
                  child: IconTheme(
                    data: IconThemeData(
                      color: p.text4,
                      size: CloudyControls.arrow,
                    ),
                    child: const CloudyIcon(CloudyIcons.chevronDown),
                  ),
                ),
              ],
            ),
          ),
          CloudyFold(
            open: _open,
            child: Focus(
              focusNode: _inside,
              skipTraversal: true,
              canRequestFocus: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  widget.flush ? 0 : CloudySpace.inset,
                  4,
                  widget.flush ? 0 : CloudySpace.inset,
                  // Rows that inset themselves keep the space over and under
                  // them that they have in any block.
                  widget.flush ? 4 : CloudySpace.inset,
                ),
                child: DefaultTextStyle(
                  style: CloudyType.reading.copyWith(color: p.text),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
