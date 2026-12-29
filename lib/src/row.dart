// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The row: one thing in a block, a group or a list, with what it says and
// where it leads.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/entry.dart' show CloudyEntryMark;
import 'package:cloudy_xui/src/group.dart' show CloudyMark;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart'
    show CloudyMenuEntry, CloudyPartMenu, cloudyOpens;
import 'package:cloudy_xui/src/moving.dart' show CloudyTinted;
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/panel_rows.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:material_ui/material_ui.dart';

/// One thing on a line: a mark, its name, a note under it, a value at the end
/// and an arrow when it opens a page.
///
/// ```dart
/// CloudyRow(
///   'desktop',
///   leading: const PresenceDot(online: true),
///   value: 'Online',
///   opens: true,
///   onPressed: () => openComputer(context, desktop),
/// )
/// ```
///
/// It stands in a `CloudyBlock` or a `CloudyGroup`, or straight in a list. A
/// row that holds a control is a `CloudySettingRow`.
class CloudyRow extends StatefulWidget {
  /// A row named [label].
  const CloudyRow(
    this.label, {
    super.key,
    this.note,
    this.leading,
    this.value,
    this.trailing,
    this.opens = false,
    this.danger = false,
    this.enabled = true,
    this.onPressed,
    this.menu,
    this.panel,
    this.id,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyRow: a press does one thing; give it onPressed, menu or panel',
       );

  /// What it is, sentence case.
  final String label;

  /// A line or two under [label].
  final String? note;

  /// A mark or an icon before the text, centred in a place of 20 px and never
  /// larger than that. In a row of a part's panel the place is 18 px, as in a
  /// menu, and what is larger is drawn smaller.
  final Widget? leading;

  /// A short value at the row's end; under the label where both do not fit.
  final String? value;

  /// Something drawn at the row's end, after [value]: a ring, a tag.
  final Widget? trailing;

  /// Whether pressing it opens a page: an arrow at the end says so.
  final bool opens;

  /// Whether it does something that cannot be undone.
  final bool danger;

  /// Whether it can be pressed now. Off, it keeps its place and goes pale.
  final bool enabled;

  /// Runs on a press. With neither this nor a [menu] nor a [panel] the row only
  /// shows.
  final VoidCallback? onPressed;

  /// The rows of the menu a press opens, in the place of [onPressed]: see
  /// `CloudyMenuEntry`. With one that has no row this one only shows.
  final List<CloudyMenuEntry>? menu;

  /// Builds what stands in the small panel a press opens, in the place of
  /// [onPressed]: see `CloudyButton.panel`.
  final WidgetBuilder? panel;

  /// What a page grows out of it by: see `CloudyBlockRow.id`.
  final Object? id;

  /// What a screen reader says for the row; null says [label], [note] and
  /// [value].
  final String? semanticLabel;

  /// Its focus node; it makes its own when null.
  final FocusNode? focusNode;

  /// Whether it takes focus when it appears.
  final bool autofocus;

  @override
  State<CloudyRow> createState() => _CloudyRowState();
}

class _CloudyRowState extends State<CloudyRow> with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyRow(:label, :note, :leading, :trailing, :enabled) = widget;
    final inPanel =
        (widget.onPressed != null || cloudyOpens(widget.menu, widget.panel)) &&
        CloudyPanelRows.around(context) != null;
    final quiet = enabled ? p.text4 : p.textDisabled;
    final colour = !enabled
        ? p.textDisabled
        : widget.danger
        ? p.dangerText
        : p.text;
    final value = widget.value == null
        ? null
        : CloudyWords(
            widget.value,
            key: ValueKey(('value', label)),
            vsync: this,
            keeps: AlignmentDirectional.centerEnd,
            style: CloudyType.note.copyWith(
              color: quiet,
              fontFeatures: CloudyType.tnum,
            ),
          );
    final content = Row(
      spacing: inPanel ? CloudySpace.inset : CloudySpace.beside,
      children: [
        if (leading != null)
          if (inPanel)
            CloudyEntryMark(
              colour: enabled && !widget.danger ? p.text3 : colour,
              child: leading,
            )
          else
            CloudyMark(child: leading),
        Expanded(
          child: CloudyPair(
            row: (
              vsync: this,
              of: label,
              colour: colour,
              least: inPanel
                  ? CloudyPanelRoom.least(noted: note != null)
                  : cloudyRowLeast(noted: note != null),
            ),
            text: CloudyOwnWay(
              label,
              style: CloudyType.row.copyWith(color: colour),
            ),
            note: CloudyWords(
              note,
              key: ValueKey(('note', label)),
              vsync: this,
              style: CloudyType.note.copyWith(color: quiet),
            ),
            underGap: 2,
            end: trailing == null
                ? value
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CloudySpace.beside,
                    children: [
                      if (value != null) Flexible(child: value),
                      trailing,
                    ],
                  ),
          ),
        ),
        if (widget.opens)
          CloudyTinted(
            vsync: this,
            colour: quiet,
            child: CloudyRowArrow(colour: quiet),
          ),
      ],
    );
    final semanticLabel = widget.semanticLabel;
    final spoken = semanticLabel ?? [label, ?note, ?widget.value].join(', ');
    return CloudyPartMenu(
      menu: widget.menu,
      panel: widget.panel,
      onPressed: widget.onPressed,
      enabled: enabled,
      semanticLabel: spoken,
      builder: (context, onPressed) {
        final listed = (
          what: widget.key ?? widget.id ?? label,
          noted: note != null,
          leads: leading != null,
        );
        if (onPressed == null) {
          return CloudyBlockRow(
            listed: listed,
            child: semanticLabel == null
                ? content
                : Semantics(
                    label: semanticLabel,
                    excludeSemantics: true,
                    child: content,
                  ),
          );
        }
        return CloudyBlockRow.pressable(
          onPressed: enabled ? onPressed : null,
          id: widget.id,
          semanticLabel: spoken,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          listed: listed,
          child: content,
        );
      },
    );
  }
}

/// The least height of what is in a row, its label [noted] or not, inside the
/// [around] px its part keeps over and under it. Internal.
double cloudyRowLeast({required bool noted, double around = 16}) =>
    (noted ? CloudyControls.rowNoted : CloudyControls.row) - around;

/// The arrow at the end of a row that opens a page. Internal.
class CloudyRowArrow extends StatelessWidget {
  /// Draws the arrow in [colour].
  const CloudyRowArrow({required this.colour, super.key});

  /// The arrow's colour.
  final Color colour;

  @override
  Widget build(BuildContext context) => IconTheme(
    data: IconThemeData(color: colour, size: CloudyControls.arrow),
    child: Transform.flip(
      flipX: Directionality.of(context) == TextDirection.rtl,
      child: const CloudyIcon(CloudyIcons.chevronRight),
    ),
  );
}
