// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What an app hands a data table: its columns, its rows, and how it is sorted.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/widgets.dart';

/// Which way a column is sorted.
enum CloudySortDirection {
  /// Not at all.
  none,

  /// Smallest or first on top.
  ascending,

  /// Largest or last on top.
  descending,
}

/// Which column sorts and which way. Immutable; the app holds it and hands it
/// back to the table.
@immutable
class CloudyTableSort {
  /// Constructs a [CloudyTableSort].
  const CloudyTableSort({this.key, this.direction = CloudySortDirection.none});

  /// No column sorts.
  static const CloudyTableSort none = CloudyTableSort();

  /// The sorted column's [CloudyTableColumn.sortKey]; null when none sorts.
  final Object? key;

  /// The direction [key] sorts in.
  final CloudySortDirection direction;

  /// The sort after a press on the name of [column]: the same column steps
  /// none, ascending, descending, none; another column starts at ascending, and
  /// every other column reads none.
  CloudyTableSort next(Object column) => CloudyTableSort(
    key: column,
    direction: switch (directionOf(column)) {
      CloudySortDirection.none => CloudySortDirection.ascending,
      CloudySortDirection.ascending => CloudySortDirection.descending,
      CloudySortDirection.descending => CloudySortDirection.none,
    },
  );

  /// How [column] is sorted: [direction] for the sorted one, none for every
  /// other.
  CloudySortDirection directionOf(Object column) =>
      column == key ? direction : CloudySortDirection.none;

  @override
  bool operator ==(Object other) =>
      other is CloudyTableSort &&
      other.key == key &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(key, direction);

  @override
  String toString() => 'CloudyTableSort($key, ${direction.name})';
}

/// One column: its name, whether it holds numbers, the key that makes it
/// sortable, and how narrow it may get.
@immutable
class CloudyTableColumn {
  /// Constructs a [CloudyTableColumn].
  const CloudyTableColumn({
    required this.label,
    this.numeric = false,
    this.sortKey,
    this.minWidth = readable,
  });

  /// The least width a column of long text keeps when none is named: three or
  /// four words to a line.
  static const double readable = 140;

  /// What the column is called.
  final String label;

  /// Whether the column holds numbers: its name and its cells end at the right,
  /// the digits equally wide, so that they can be compared down the column.
  final bool numeric;

  /// The key [CloudyTableSort] carries for this column; null leaves it
  /// unsorted.
  final Object? sortKey;

  /// How narrow the column may get when its text could go on, at the plain
  /// text size. A column of short text is only as wide as that. When the
  /// columns do not fit, the table scrolls sideways.
  final double minWidth;
}

/// One row: its identity, one widget per column, the name of its selection box,
/// and whether that box can act.
@immutable
class CloudyTableRow {
  /// Constructs a [CloudyTableRow].
  const CloudyTableRow({
    required this.key,
    required this.cells,
    this.selectLabel,
    this.selectable = true,
  });

  /// The row's identity in `CloudyDataTable.selected`.
  final Object key;

  /// One widget per column; text takes the letters of its column. Beside a text
  /// of several lines the others stand on its first one.
  final List<Widget> cells;

  /// What a screen reader calls the selection box (`Select api-gateway`).
  final String? selectLabel;

  /// Whether the row can be picked, true by default. One that cannot shows a
  /// box that is off, quiet when its key is in `CloudyDataTable.selected`,
  /// takes no tap on the box or the row and no key, is no Tab stop, and reads
  /// disabled with its state to a screen reader. Select-all neither counts it
  /// nor changes it, so its key stays in `CloudyDataTable.selected` exactly as
  /// the app put it.
  final bool selectable;
}
