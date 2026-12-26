// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The facts of one thing: names and their values, to be read. Each is a row of
// a block and stands by the same rule as every other row of the package; its
// own are the value, which leads, and the press that copies it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/comings.dart';
import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/glued_text.dart' show cloudyCodeFeatures;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart' show CloudyReadingOrder;
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/row.dart' show cloudyRowLeast;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/widgets.dart';

/// Where a [CloudyInfoTable] puts its values.
enum CloudyInfoLayout {
  /// Every value begins at one edge beside the names, and a long one takes
  /// several lines there: for a wide place, where a value at the row's end
  /// would stand far from its name. Where the names need more than half the
  /// row it is [trailing].
  keyColumn,

  /// Every value ends its row, and one that has no room there goes under its
  /// name, alone, while the others stay where they are.
  trailing,
}

/// One fact of a [CloudyInfoTable]: what it is, and its value.
@immutable
class CloudyInfoRow {
  /// A fact with a machine's [value], in the letters of code: a path, an
  /// address, a commit. It reads from left to right in every language.
  const CloudyInfoRow({
    required this.key,
    required String this.value,
    this.mark,
    this.onCopy,
  }) : text = null,
       child = null;

  /// A fact with a [text] for people.
  const CloudyInfoRow.text({
    required this.key,
    required String this.text,
    this.mark,
    this.onCopy,
  }) : value = null,
       child = null;

  /// A fact whose value is a widget of its own size: a tag, a ring, a button.
  const CloudyInfoRow.child({required this.key, required Widget this.child})
    : value = null,
      text = null,
      mark = null,
      onCopy = null;

  /// What the fact is, sentence case. A row is known by it: one that is new
  /// opens in its place, and one that is gone folds away.
  final String key;

  /// The machine value; null unless built by the default constructor.
  final String? value;

  /// The text value; null unless built by [CloudyInfoRow.text].
  final String? text;

  /// The widget value; null unless built by [CloudyInfoRow.child].
  final Widget? child;

  /// A sign before the value that shows how it stands: a `CloudyStateMark`. The
  /// value says the same in words, so a screen reader hears it once.
  final Widget? mark;

  /// The clipboard write, as `CloudyCopyChip.onCopy`: the whole row copies on a
  /// tap, and the sign at its end becomes a check, or an error sign when it
  /// throws. Null only shows the value.
  final FutureOr<void> Function()? onCopy;
}

/// The facts of one thing, to be read: a session, a computer, an account.
///
/// ```dart
/// CloudyInfoTable(
///   rows: [
///     CloudyInfoRow.text(
///       key: 'State',
///       text: online ? 'Online' : 'Not reached',
///       mark: CloudyStateMark(
///         online ? CloudyMarkState.done : CloudyMarkState.unknown,
///       ),
///     ),
///     CloudyInfoRow(
///       key: 'Address',
///       value: host,
///       onCopy: () => Clipboard.setData(ClipboardData(text: host)),
///     ),
///     CloudyInfoRow(key: 'Folder', value: folder),
///   ],
/// )
/// ```
///
/// It is a block of its own, a nested one inside another, and in a
/// `CloudyGroup` its rows are rows of the group. A value is never cut and never
/// ends in dots. Given another value a row changes in place.
///
/// What is changed is a `CloudySettingRow`, what leads to a page a `CloudyRow`,
/// and what is known about a thing in one line a `CloudyMetaLine`. For values
/// that are compared line by line take a `CloudyDataTable`.
class CloudyInfoTable extends StatelessWidget {
  /// The facts [rows].
  const CloudyInfoTable({
    required this.rows,
    super.key,
    this.layout = CloudyInfoLayout.trailing,
    this.copyLabel = 'Copy',
  });

  /// The facts, top to bottom.
  final List<CloudyInfoRow> rows;

  /// Where the values stand.
  final CloudyInfoLayout layout;

  /// What a screen reader calls the press of a row that copies, before its
  /// name.
  final String copyLabel;

  // A row's label, stepped back behind the value.
  static final TextStyle _name = CloudyType.row.copyWith(
    fontWeight: CloudyType.w400,
  );

  // The names' column where they are short, so that several tables on a page
  // share their edge.
  static const double _column = 140;

  double? _columnOf(BuildContext context) {
    if (layout == CloudyInfoLayout.trailing) return null;
    final scaler = MediaQuery.textScalerOf(context);
    final bold = MediaQuery.boldTextOf(context);
    var widest = 0.0;
    for (final row in rows) {
      final name = TextPainter(
        text: TextSpan(
          text: row.key,
          style: bold ? _name.copyWith(fontWeight: FontWeight.bold) : _name,
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      widest = math.max(widest, name.width);
      name.dispose();
    }
    return math.max(_column, widest.ceilToDouble() + _apart);
  }

  // A name to its value.
  static const double _apart = CloudySpace.s6;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final within = CloudySlot.maybeOf(context);
    final ground = CloudyGround.maybeOf(context);
    final nested = ground != null || CloudyCardGround.of(context);
    final column = _columnOf(context);
    return DefaultTextStyle(
      // Nothing the page sets for its own text may cut a value.
      style: CloudyType.row.copyWith(color: p.text),
      child: CloudyComings(
        builder: (children) => CloudyRows(children: children),
        around: (i, n, child) => CloudySlot(
          tone: within?.tone ?? ground?.tone ?? CloudyTone.plain,
          nested: within?.nested ?? nested,
          inTray: within?.inTray ?? false,
          first: (within?.first ?? true) && i == 0,
          last: (within?.last ?? true) && i == n - 1,
          child: child,
        ),
        entries: [
          for (final row in rows)
            (
              id: row.key,
              child: _Fact(row, column: column, copyLabel: copyLabel),
            ),
        ],
      ),
    );
  }
}

/// The name of a fact, stepped back, and its value at the end of the line or
/// under it. Internal.
class CloudyFactLine extends StatelessWidget {
  /// The fact called [name].
  const CloudyFactLine(
    this.name, {
    required this.vsync,
    required this.ink,
    required this.value,
    super.key,
    this.column,
  });

  /// The letters of a machine's value: as high and as strong as the words of
  /// the other values.
  static final TextStyle machine = CloudyType.codeWord.copyWith(
    height: 20 / 13,
    fontWeight: CloudyType.w500,
    fontFeatures: cloudyCodeFeatures,
  );

  /// What the fact is.
  final String name;

  /// The clock of the row.
  final TickerProvider vsync;

  /// The colour of [name].
  final Color ink;

  /// How far from the start the values begin; null ends the row with them.
  final double? column;

  /// Its value.
  final Widget value;

  // A value that outgrows its line goes under its name as one move with the
  // row's height.
  @override
  Widget build(BuildContext context) => CloudySwap(
    room: CloudySwapRoom.glides,
    late: false,
    child: CloudyPair(
      row: (
        vsync: vsync,
        of: name,
        colour: ink,
        least: cloudyRowLeast(noted: false),
      ),
      moves: true,
      column: column,
      gap: CloudyInfoTable._apart,
      underGap: CloudySpace.cut,
      text: Text(name, style: CloudyInfoTable._name.copyWith(color: ink)),
      end: value,
    ),
  );
}

class _Fact extends StatefulWidget {
  const _Fact(this.row, {required this.column, required this.copyLabel});

  final CloudyInfoRow row;
  final double? column;
  final String copyLabel;

  @override
  State<_Fact> createState() => _FactState();
}

class _FactState extends State<_Fact> with TickerProviderStateMixin {
  CloudyCopyBeat? _beat;

  @override
  void dispose() {
    _beat?.dispose();
    super.dispose();
  }

  void _copy() {
    cloudySelectionTick(context);
    _beat!.copy(widget.row.onCopy);
  }

  Widget _value(CloudyPalette p) {
    final CloudyInfoRow(:key, :value, :text, :child, :mark) = widget.row;
    if (child != null) return child;
    final machine = value != null;
    final direction = Directionality.of(context);
    // The side the value holds on to while it changes.
    final atEnd = widget.column == null;
    final toRight = atEnd == (direction == TextDirection.ltr);
    final words = CloudyWords(
      value == null ? text : cloudyDrawnCode(value),
      key: ValueKey(key),
      vsync: this,
      keeps: machine
          ? AlignmentDirectional(toRight ? 1 : -1, 0)
          : atEnd
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      // The sign before it glides along.
      glidesWidth: mark != null,
      // The row round it does that.
      glidesHeight: false,
      style: machine
          ? CloudyFactLine.machine.copyWith(color: p.text)
          : CloudyType.row.copyWith(
              color: p.text,
              // Figures of one width would tear a 1 out of its number.
              fontFeatures: const [],
            ),
    );
    final said = machine
        ? Directionality(textDirection: TextDirection.ltr, child: words)
        : words;
    if (mark == null) return said;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.point,
      children: [
        mark,
        Flexible(child: said),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyInfoRow(:key, :value, :text, :child, :onCopy) = widget.row;
    final pair = CloudyFactLine(
      key,
      vsync: this,
      ink: p.text3,
      column: widget.column,
      value: _value(p),
    );
    if (onCopy == null) {
      return CloudyBlockRow(
        child: child != null
            // A button in it is found after the name.
            ? CloudyReadingOrder(child: pair)
            : Semantics(
                container: true,
                label: '$key, ${value ?? text}',
                excludeSemantics: true,
                child: pair,
              ),
      );
    }
    final beat = _beat ??= CloudyCopyBeat(
      logName: 'cloudy_xui.CloudyInfoTable',
    );
    return ListenableBuilder(
      listenable: beat,
      child: pair,
      builder: (context, pair) => CloudyBlockRow.pressable(
        onPressed: _copy,
        semanticLabel: beat.state == CloudyCopyBeatState.rest
            ? '${widget.copyLabel} $key'
            : beat.label(widget.copyLabel),
        semanticValue: value ?? text,
        child: Row(
          spacing: CloudySpace.beside,
          children: [
            Expanded(child: pair!),
            IconTheme(
              data: IconThemeData(
                color: p.text3,
                size: CloudyControls.glyphInText,
              ),
              child: CloudyCopyGlyph(state: beat.state),
            ),
          ],
        ),
      ),
    );
  }
}
