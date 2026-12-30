// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/src/group.dart' show CloudyMark;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:material_ui/material_ui.dart';

/// A heading for rows the list builds as they come into view.
///
/// The app holds [open] and decides where focus goes when the rows leave.
/// For a single body that keeps its state while shut, use `CloudyDisclosure`.
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     SliverToBoxAdapter(child: Summary(jobs)),
///     SliverToBoxAdapter(
///       child: CloudyFoldHeading(
///         title: 'Ended jobs',
///         value: '${ended.length}',
///         open: open,
///         focusNode: heading,
///         onChanged: (next) {
///           if (!next) heading.requestFocus();
///           setState(() => open = next);
///         },
///       ),
///     ),
///     CloudyGlideList<Job>.sliver(
///       items: open ? ended : const [],
///       idOf: (job) => job.id,
///       builder: (context, job) => JobRow(job),
///     ),
///   ],
/// )
/// ```
class CloudyFoldHeading extends StatefulWidget {
  /// Constructs the heading.
  const new({
    required this.title,
    required this.open,
    required this.onChanged,
    super.key,
    this.value,
    this.leading,
    this.trailing,
    this.focusNode,
    this.autofocus = false,
  });

  /// The heading, sentence case.
  final String title;

  /// Whether the rows are shown.
  final bool open;

  /// Hears the requested state. Update [open] and the list together.
  final ValueChanged<bool> onChanged;

  /// A count or a word before the arrow.
  final String? value;

  /// A mark or an icon before the heading.
  final Widget? leading;

  /// A tag or mark after [value]. Include its meaning in [title] for readers.
  final Widget? trailing;

  /// The heading's focus node.
  final FocusNode? focusNode;

  /// Whether the heading takes focus when it appears.
  final bool autofocus;

  @override
  State<CloudyFoldHeading> createState() => _CloudyFoldHeadingState();
}

class _CloudyFoldHeadingState extends State<CloudyFoldHeading>
    with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyBlockRow.pressable(
      onPressed: () {
        CloudyOpenedByHand.tell(context);
        widget.onChanged(!widget.open);
      },
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      expanded: widget.open,
      drawsIn: false,
      semanticLabel: [widget.title, ?widget.value].join(', '),
      child: Row(
        spacing: CloudySpace.beside,
        children: [
          if (widget.leading case final leading?) CloudyMark(child: leading),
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
            turned: widget.open,
            child: const IconTheme(
              data: IconThemeData(size: CloudyControls.arrow),
              child: CloudyIcon(
                CloudyIcons.chevronDown,
                tone: CloudyIconTone.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
