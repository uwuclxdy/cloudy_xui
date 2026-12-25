// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A table in running text: words alone, as an answer writes them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/data_table.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:flutter/foundation.dart' show internal, listEquals;
import 'package:flutter/widgets.dart';

/// A table among the blocks of a `CloudyProse`, as a `CloudyDataTable` draws
/// one, from words alone.
///
/// ```dart
/// CloudyProseTable(
///   head: const ['Time', 'Backup', 'Photo copy'],
///   rows: const [
///     [TextSpan(text: '01:15'), TextSpan(text: '-'), TextSpan(text: '141 MB/s')],
///     [TextSpan(text: '01:45'), TextSpan(text: '11 MB/s'), TextSpan(text: '23 MB/s')],
///   ],
/// )
/// ```
///
/// One wider than its place scrolls sideways inside itself, and the first
/// column, which names each row, stays in sight. A column of figures ends at
/// the right, so they can be compared; which one is, the table reads off the
/// words. A row shorter than the [head] is filled up with nothing, so a table
/// may be handed in while it is still being written.
class CloudyProseTable extends StatelessWidget {
  /// Constructs the table.
  const CloudyProseTable({required this.head, required this.rows, super.key});

  /// What each column is called.
  final List<String> head;

  /// The rows, first to last: one text for each column.
  final List<List<InlineSpan>> rows;

  /// Whether [other] shows the same table. Internal.
  @internal
  bool showsWhat(CloudyProseTable other) {
    if (!listEquals(head, other.head) || rows.length != other.rows.length) {
      return false;
    }
    for (var i = 0; i < rows.length; i++) {
      if (!listEquals(rows[i], other.rows[i])) return false;
    }
    return true;
  }

  // A figure with what it counts: `4%`, `-1,200`, `11 MB/s`, `3.5 ms`. A date
  // is words.
  static final RegExp _figure = RegExp(
    r'^[-+~\u2212\u00B1$\u20AC\u00A3]? ?\d[\d.,:]*( ?(%|x|k|ns|us|\u00B5s|ms|s|min|h|d'
    r'|px|dp|fps|tok(/s?)?|[KMGTP](i?B|bit)?(/s?)?|[$\u20AC\u00A3]))?$',
  );

  // What stands for no figure.
  static const Set<String> _none = {'', '-', '\u2013', '\u2014', 'n/a'};

  // The last row has no veto: it may still be on its way, and a column would
  // jump from one side to the other with every letter.
  bool _counts(int column) {
    if (column == 0) return false;
    var any = false;
    for (final (i, row) in rows.indexed) {
      if (column >= row.length) continue;
      final words = row[column].toPlainText().trim();
      if (_none.contains(words)) continue;
      if (_figure.hasMatch(words)) {
        any = true;
      } else if (i < rows.length - 1 || !any) {
        return false;
      }
    }
    return any;
  }

  @override
  Widget build(BuildContext context) => CloudyWordsGround(
    // Its rows come in by themselves.
    ground: null,
    child: CloudyDataTable(
      columns: [
        for (final (i, label) in head.indexed)
          CloudyTableColumn(label: label, numeric: _counts(i)),
      ],
      rows: [
        for (final (i, row) in rows.indexed)
          CloudyTableRow(
            key: i,
            cells: [
              for (var column = 0; column < head.length; column++)
                _Words(column < row.length ? row[column] : const TextSpan()),
            ],
          ),
      ],
    ),
  );
}

/// The words of a cell, in the letters of its column.
class _Words extends StatelessWidget {
  const _Words(this.span);

  final InlineSpan span;

  // A code word is set for longer lines than those of a table, and would move
  // its line off the others of its row.
  static final StrutStyle _strut = StrutStyle.fromTextStyle(
    CloudyType.note,
    forceStrutHeight: true,
  );

  @override
  Widget build(BuildContext context) => cloudyHoldsGlue(span)
      ? CloudyGluedText(
          span,
          style: DefaultTextStyle.of(context).style,
          strut: _strut,
        )
      : Text.rich(span);
}
