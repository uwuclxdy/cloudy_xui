// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The group: rows under a name, in a tray sunk into the page.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/comings.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:material_ui/material_ui.dart';

/// Rows that belong together under a name: a tray sunk into the page carries
/// the name, and a drawing before it, over the rows.
///
/// ```dart
/// CloudyGroup(
///   'Notifications',
///   leading: const CloudyIcon(CloudyIcons.bell),
///   children: [
///     CloudySettingRow(
///       label: 'A build fails',
///       value: _fails,
///       onChanged: (on) => setState(() => _fails = on),
///     ),
///   ],
/// )
/// ```
///
/// Each child is one row of a block, as in a `CloudyBlock`: a
/// `CloudySettingRow`, a `CloudyRow`, a `CloudyDisclosure`, a `CloudyBlockRow`,
/// a widget that builds one, or anything else, which gets a row's ground and
/// room. A row that is there only at times lies in a `CloudyFold`: shut, it
/// leaves no cut behind.
///
/// Groups stand [CloudySpace.between] apart in a list inset by
/// [CloudySpace.edge]. A page with one obvious list needs no name: give it a
/// `CloudyBlock`.
class CloudyGroup extends StatelessWidget implements CloudyOwnBlock {
  /// The rows [children] under [name].
  const CloudyGroup(
    this.name, {
    required this.children,
    super.key,
    this.leading,
    this.value,
    this.trailing,
  });

  /// What the rows have in common, sentence case; a screen reader hears it as
  /// a heading.
  final String name;

  /// A drawing before the name, over the marks of the rows.
  final Widget? leading;

  /// A count or a word at the head's end, over the values of the rows.
  final String? value;

  /// One small button at the head's end, after [value].
  final Widget? trailing;

  /// The rows, top to bottom. One with a key opens as it comes and folds away
  /// as it goes; without keys nobody can tell which one it was.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.allBlock,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GroupHead(this),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CloudySpace.nested,
              0,
              CloudySpace.nested,
              CloudySpace.nested,
            ),
            // The rows keep the tones they have on the page and take the
            // corners of what lies in a block: the tray rounds them off.
            child: CustomPaint(
              foregroundPainter: _Corners(p.well),
              child: CloudyOpaqueGround(
                kind: CloudyGroundKind.card,
                child: CloudyComings(
                  builder: (children) => CloudyRows(children: children),
                  around: (i, n, child) => CloudySlot(
                    tone: CloudyTone.plain,
                    nested: false,
                    first: i == 0,
                    last: i == n - 1,
                    inTray: true,
                    child: CloudyPlace(child: child),
                  ),
                  entries: [
                    for (final child in children) (id: child.key, child: child),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupHead extends StatefulWidget {
  const _GroupHead(this.group);

  final CloudyGroup group;

  @override
  State<_GroupHead> createState() => _GroupHeadState();
}

class _GroupHeadState extends State<_GroupHead> with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyGroup(:name, :leading, :value, :trailing) = widget.group;
    final text = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        header: true,
        child: Text(name, style: CloudyType.name.copyWith(color: p.text)),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CloudyControls.groupHead),
      child: Padding(
        // The name stands over the rows' own text, the drawing over their
        // marks.
        padding: EdgeInsetsDirectional.only(
          start: CloudySpace.nested + CloudySpace.inset,
          end: CloudySpace.nested + (trailing == null ? CloudySpace.inset : 0),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              CloudyMark(child: leading),
              const SizedBox(width: CloudySpace.beside),
            ],
            Expanded(
              child: value == null
                  ? text
                  : CloudyPair(
                      text: text,
                      underGap: 0,
                      end: CloudyWords(
                        value,
                        vsync: this,
                        keeps: AlignmentDirectional.centerEnd,
                        style: CloudyType.note.copyWith(
                          color: p.text4,
                          fontFeatures: CloudyType.tnum,
                        ),
                      ),
                    ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The place at a row's start that its mark or its drawing is centred in, so
/// the texts of the rows under each other share one edge. Internal.
class CloudyMark extends StatelessWidget {
  /// Centres [child] in the place.
  const CloudyMark({required this.child, super.key});

  /// A mark, an icon or a small picture, 20 wide at most.
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: CloudyControls.mark,
    child: Center(
      child: IconTheme.merge(
        data: IconThemeData(
          color: CloudyTokens.of(context).palette.text3,
          size: CloudyControls.glyph,
        ),
        child: child,
      ),
    ),
  );
}

/// Rounds the rows off to the corners of what lies in a block, whichever of
/// them is the first or the last to be seen.
class _Corners extends CustomPainter {
  const _Corners(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawDRRect(
      RRect.fromRectAndRadius(box, Radius.zero),
      CloudyRadii.allNested.toRRect(box),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_Corners oldDelegate) => oldDelegate.colour != colour;
}
