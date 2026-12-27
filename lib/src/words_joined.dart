// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Puts the texts of a copy together as they are read: what stands under one
// another on lines of its own, the cells of a table with a tab between them.
// Flutter puts the texts of a selection end to end. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/glued_text.dart'
    show CloudyPlainWords, cloudyPlainWords;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Joins what is copied of the texts in [child]. Outside a selection it is
/// [child] alone.
class CloudyJoinedWords extends StatefulWidget {
  /// Texts under one another, with a line break between two of them.
  const CloudyJoinedWords({required this.child, super.key})
    : _joins = _Joins.under,
      row = 0,
      column = 0,
      leaves = false;

  /// A table of [CloudyJoinedWords.cell]s.
  const CloudyJoinedWords.table({required this.child, super.key})
    : _joins = _Joins.table,
      row = 0,
      column = 0,
      leaves = false;

  /// What a cell holds.
  const CloudyJoinedWords.cell({
    required this.row,
    required this.column,
    required this.child,
    super.key,
    this.leaves = false,
  }) : _joins = _Joins.cell;

  final _Joins _joins;

  /// The cell's row, counted from the top.
  final int row;

  /// Its column, counted from where a row is read from.
  final int column;

  /// Whether its row is gone from the table and only fades out.
  final bool leaves;

  /// The texts.
  final Widget child;

  @override
  State<CloudyJoinedWords> createState() => _CloudyJoinedWordsState();
}

enum _Joins { under, table, cell }

class _CloudyJoinedWordsState extends State<CloudyJoinedWords> {
  late final CloudyWordsJoiner _joiner = switch (widget._joins) {
    _Joins.under => CloudyWordsJoiner(_box),
    _Joins.table => _TableJoiner(_box),
    _Joins.cell => _CellJoiner(_box),
  };

  RenderBox _box() => context.findRenderObject()! as RenderBox;

  @override
  void dispose() {
    _joiner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) return widget.child;
    if (widget.leaves) return SelectionContainer.disabled(child: widget.child);
    if (_joiner case final _CellJoiner cell) {
      cell
        ..row = widget.row
        ..column = widget.column;
    }
    return SelectionContainer(delegate: _joiner, child: widget.child);
  }
}

/// What says something of its own among the words round it: a card, a notice, a
/// button. A mark in a message or an answer passes over [child], and code in it
/// is marked by itself; an app's own selection takes its words along.
class CloudyApart extends StatelessWidget {
  /// Keeps [child] out of the words it stands in.
  const CloudyApart({required this.child, super.key});

  /// What says it.
  final Widget child;

  /// Whether [box] stands for such a thing.
  static bool isAt(Object box) =>
      box is RenderMetaData && box.metaData is CloudyApart;

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) return child;
    var marks = false;
    context.visitAncestorElements((above) {
      final widget = above.widget;
      if (widget case SelectionContainer(:final CloudyWordsJoiner delegate)) {
        marks = delegate.marks;
      }
      return !marks && widget is! SelectableRegion;
    });
    if (!marks) return child;
    return MetaData(
      metaData: this,
      child: SelectionContainer.disabled(child: child),
    );
  }
}

/// Holds texts in a selection, and may be held by another holder. The one round
/// it takes it in after a picture, and at every second step out Flutter asks
/// for none: a press or a "Select all" would find nothing in the outer ones
/// until something else is drawn. Internal.
mixin CloudyHoldsWords on StaticSelectionContainerDelegate {
  @override
  void didChangeSelectables() {
    final had = value.hasContent;
    super.didChangeSelectables();
    if (value.hasContent != had) WidgetsBinding.instance.ensureVisualUpdate();
  }
}

/// The texts that stand under one another in a box.
class CloudyWordsJoiner extends StaticSelectionContainerDelegate
    with CloudyHoldsWords {
  /// Joins the texts in the box that [_box] finds.
  CloudyWordsJoiner(this._box, {this.marks = false});

  final RenderBox Function() _box;

  /// Whether they are all the words of a message or an answer, which a chat
  /// marks.
  final bool marks;

  /// The parts in the order they are read in.
  List<Selectable> get inOrder => selectables;

  /// The single texts under this, in the order they are read in.
  List<Selectable> get texts {
    final found = <Selectable>[];
    void look(SelectionContainerDelegate? at) {
      final parts = switch (at) {
        final CloudyWordsJoiner joiner => joiner.inOrder,
        final MultiSelectableSelectionContainerDelegate all => all.selectables,
        _ => const <Selectable>[],
      };
      for (final part in parts) {
        final held = _heldBy(part);
        held == null ? found.add(part) : look(held);
      }
    }

    look(this);
    return found;
  }

  static SelectionContainerDelegate? _heldBy(Selectable part) =>
      part is State<SelectionContainer>
      ? (part as State<SelectionContainer>).widget.delegate
      : null;

  /// What is read of [part] as far as it is selected; null where nothing is.
  static String? _said(Selectable part) {
    final text = part.getSelectedContent()?.plainText;
    if (text == null) return null;
    // Whatever holds texts has led back to what those stand for. Each `Text`
    // of an app is a holder as well, of itself alone.
    final holder = _heldBy(part);
    if (holder is CloudyPlainWords ||
        holder is MultiSelectableSelectionContainerDelegate &&
            holder.selectables.any((part) => _heldBy(part) != null)) {
      return text;
    }
    // The signs of a code word in it are known by where they stand, so they go
    // first.
    final words = cloudyPlainWords(text);
    return cloudyIsDrawn(words) ? cloudyUndrawn(words) : words;
  }

  // A line of the one may hang into the line of the other by so much.
  static const double _hangs = 4;

  String _between(Selectable a, Selectable b) {
    final box = _box();
    Rect placed(Selectable part) => MatrixUtils.transformRect(
      part.getTransformTo(box),
      part.boundingBoxes.reduce((all, one) => all.expandToInclude(one)),
    );
    return placed(b).top >= placed(a).bottom - _hangs ? '\n' : ' ';
  }

  // Code ends its last line, and what stands under it begins on another.
  static String _open(String said) =>
      said.endsWith('\n') ? said.substring(0, said.length - 1) : said;

  @override
  SelectedContent? getSelectedContent() {
    final all = StringBuffer();
    var any = false;
    Selectable? last;
    for (final part in inOrder) {
      final said = _said(part);
      if (said == null) continue;
      any = true;
      if (said.isEmpty) continue;
      if (last != null) all.write(_between(last, part));
      all.write(_open(said));
      last = part;
    }
    return any ? SelectedContent(plainText: '$all') : null;
  }
}

class _CellJoiner extends CloudyWordsJoiner {
  _CellJoiner(super._box);

  int row = 0;
  int column = 0;

  // A row of the table is one line.
  @override
  String _between(Selectable a, Selectable b) => ' ';
}

class _TableJoiner extends CloudyWordsJoiner {
  _TableJoiner(super._box);

  // Texts are in cells alone; whatever is not comes behind them.
  static const int _outside = 1 << 30;

  static (int, int) _placeOf(Selectable part) =>
      switch (CloudyWordsJoiner._heldBy(part)) {
        _CellJoiner(:final row, :final column) => (row, column),
        _ => (_outside, 0),
      };

  // On the screen a table that is read from the right begins with its last
  // column.
  @override
  List<Selectable> get inOrder => [...selectables]
    ..sort((a, b) {
      final (rowA, columnA) = _placeOf(a);
      final (rowB, columnB) = _placeOf(b);
      return rowA == rowB ? columnA - columnB : rowA - rowB;
    });

  @override
  SelectedContent? getSelectedContent() {
    final all = StringBuffer();
    (int, int)? last;
    for (final cell in inOrder) {
      final said = cell.getSelectedContent()?.plainText;
      if (said == null) continue;
      final (row, column) = _placeOf(cell);
      if (last case (final lastRow, final lastColumn)) {
        final goesOn = row == lastRow;
        if (!goesOn) all.write('\n');
        all.write('\t' * math.max(0, column - (goesOn ? lastColumn : 0)));
      }
      all.write(said);
      last = (row, column);
    }
    return last == null ? null : SelectedContent(plainText: '$all');
  }
}
