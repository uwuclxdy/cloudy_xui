// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The row: one thing in a block, a group or a list, with what it says and
// where it leads.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/apple_toggle.dart' show cloudyToggleFlip;
import 'package:cloudy_xui/src/entry.dart' show CloudyEntryMark;
import 'package:cloudy_xui/src/group.dart' show CloudyMark;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart'
    show CloudyMenuEntry, CloudyPartMenu, cloudyOpens;
import 'package:cloudy_xui/src/moving.dart' show CloudyTinted;
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/panel_rows.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart'
    show CloudyRowToggle, CloudyToggle, CloudyToggleTrackState;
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
///
/// A row that ends in a `CloudyToggle` is a settings row: the whole row lights
/// and a tap anywhere flips the switch, which a screen reader hears as one
/// switch under the row's words. [onPressed], [menu] and [panel] stay off it:
/// a row that has one beside the switch reports an error in debug. A row with
/// [onPressed] and a button at its end keeps both presses, and a screen reader
/// finds both, each by its own name.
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
       ),
       assert(
         trailing is! CloudyToggle ||
             (onPressed == null && menu == null && panel == null),
         'CloudyRow: a row ending in a CloudyToggle is the settings row and '
         'flips the switch itself; drop onPressed, menu and panel, or put that '
         'press on a row of its own',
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

  /// Something drawn at the row's end, after [value]: a ring, a tag, or a
  /// `CloudyToggle`, which makes the row a settings row.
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
  final GlobalKey<CloudyToggleTrackState> _track = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyRow(:label, :note, :leading, :trailing) = widget;
    final toggle =
        trailing is CloudyToggle &&
            widget.onPressed == null &&
            widget.menu == null &&
            widget.panel == null
        ? trailing
        : null;
    final enabled =
        widget.enabled &&
        (toggle == null || toggle.onChanged != null || toggle.busy);
    final busy = toggle != null && toggle.busy && widget.enabled;
    final press =
        widget.onPressed != null || cloudyOpens(widget.menu, widget.panel);
    final inPanel =
        (press || toggle != null) && CloudyPanelRows.around(context) != null;
    final quiet = enabled ? p.text4 : p.textDisabled;
    final colour = !enabled
        ? p.textDisabled
        : widget.danger
        ? p.dangerText
        : p.text;
    final semanticLabel = widget.semanticLabel;
    final spoken = semanticLabel ?? [label, ?note, ?widget.value].join(', ');
    // A trailing control of its own keeps its node beside the row's words.
    final split = press && trailing != null && toggle == null;
    Widget words(Widget child) =>
        split ? ExcludeSemantics(child: child) : child;
    // A page the row opens wears the same name, note and value in its head:
    // what both say is the same thing, so it goes over from one into the other.
    Widget travels(String tag, String? said, Widget child) =>
        widget.id == null || said == null
        ? child
        : CloudyHero(tag: tag, words: said, child: child);
    final value = widget.value == null
        ? null
        : travels(
            'value',
            widget.value,
            CloudyWords(
              widget.value,
              key: ValueKey(('value', label)),
              vsync: this,
              keeps: AlignmentDirectional.centerEnd,
              style: CloudyType.note.copyWith(
                color: quiet,
                fontFeatures: CloudyType.tnum,
              ),
            ),
          );
    final row = Row(
      spacing: inPanel ? CloudySpace.inset : CloudySpace.beside,
      children: [
        if (leading != null)
          words(
            inPanel
                ? CloudyEntryMark(
                    colour: enabled && !widget.danger ? p.text3 : colour,
                    child: leading,
                  )
                : CloudyMark(child: leading),
          ),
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
            text: words(
              travels(
                'name',
                label,
                CloudyOwnWay(
                  label,
                  style: CloudyType.row.copyWith(color: colour),
                ),
              ),
            ),
            note: words(
              travels(
                'note',
                note,
                CloudyWords(
                  note,
                  key: ValueKey(('note', label)),
                  vsync: this,
                  style: CloudyType.note.copyWith(color: quiet),
                ),
              ),
            ),
            underGap: 2,
            under: toggle == null ? null : () => CloudyUnder.end,
            end: trailing == null
                ? value
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CloudySpace.beside,
                    children: [
                      if (value != null) Flexible(child: words(value)),
                      if (toggle == null)
                        trailing
                      else
                        CloudyRowToggle(
                          toggle: toggle,
                          enabled: enabled,
                          busy: busy,
                          label: spoken,
                          track: _track,
                        ),
                    ],
                  ),
          ),
        ),
        if (widget.opens)
          words(
            CloudyTinted(
              vsync: this,
              colour: quiet,
              child: CloudyRowArrow(colour: quiet),
            ),
          ),
      ],
    );
    final content = split ? Semantics(label: spoken, child: row) : row;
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
        if (toggle != null) {
          final onChanged = toggle.onChanged;
          void flip() {
            final track = _track.currentState;
            if (track != null) {
              track.flip(felt: CloudyPanelRows.felt);
            } else {
              cloudyToggleFlip(
                context,
                onChanged!,
                value: toggle.value,
                felt: CloudyPanelRows.felt,
              );
            }
          }

          return CloudyBlockRow.pressable(
            onPressed: enabled && onChanged != null && !toggle.busy
                ? flip
                : null,
            busy: busy,
            focusNode: widget.focusNode ?? toggle.focusNode,
            autofocus: widget.autofocus || toggle.autofocus,
            semanticLabel: spoken,
            toggled: toggle.value,
            id: widget.id,
            listed: listed,
            child: content,
          );
        }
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
          semanticLabel: split ? null : spoken,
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
