// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Selects over code that is laid out in many texts as over one, and copies the
// code itself: its line breaks, and the blanks its lines start behind, which
// are room on the screen and no signs.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyHoldsWords;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where one laid-out text starts in what is drawn of the code, how many blanks
/// of that it leaves out there, and where in it signs stand that are none of
/// the code. Internal.
typedef CloudyCodePlace = ({int start, int blanks, List<int> holds});

/// [child], a text that shows [drawn], code or words as `cloudyDrawnCode` or
/// `cloudyDrawnWords` draws them: a copy of it holds what they were made from.
/// Internal.
Widget cloudyCopiesDrawn(String drawn, Widget child) => !cloudyIsDrawn(drawn)
    ? child
    : Builder(
        builder: (context) => SelectionContainer.maybeOf(context) == null
            ? child
            : CloudyCodeSelection.joined(drawn: true, child: child),
      );

/// How much of the text in [part] is selected. Flutter puts a holder round each
/// `Text`, which knows it only of an event that went through it, and a mark in
/// a chat goes to the text itself. The sign that stands for a drawing parts a
/// text in several, and each counts from the beginning of all of it. Internal.
SelectedContentRange? cloudySelectedIn(Selectable part) {
  if (part case final State<SelectionContainer> holder) {
    if (holder.widget.delegate
        case final MultiSelectableSelectionContainerDelegate all
        when all.selectables.isNotEmpty) {
      final ends = [
        for (final text in all.selectables)
          if (cloudySelectedIn(text)
              case SelectedContentRange(:final startOffset, :final endOffset)
              when startOffset != endOffset) ...[
            startOffset,
            endOffset,
          ],
      ];
      if (ends.isEmpty) return null;
      return SelectedContentRange(
        startOffset: ends.reduce(math.min),
        endOffset: ends.reduce(math.max),
      );
    }
  }
  return part.getSelection();
}

/// Texts under one another that each hold whole lines of [code] as they are
/// drawn: a copy of any of them is taken from the code itself. Internal.
class CloudyCodeSelection extends StatefulWidget {
  /// Selects over the texts in [child], which stand at [places] in [code].
  const CloudyCodeSelection({
    required CloudyCodeText this.code,
    required this.places,
    required this.child,
    super.key,
  }) : drawn = false;

  /// Joins parts that are selected by themselves: the line break between two
  /// of them is in neither. With [drawn] they are texts of code as
  /// `cloudyDrawnCode` or `cloudyDrawnWords` draws it.
  const CloudyCodeSelection.joined({
    required this.child,
    super.key,
    this.drawn = false,
  }) : code = null,
       places = const [];

  /// Whether a copy leads from what the parts hold to what that was made from.
  final bool drawn;

  /// The code; null where [child] holds parts of it that know their own.
  final CloudyCodeText? code;

  /// The place of each text, first to last.
  final List<CloudyCodePlace> places;

  /// The texts.
  final Widget child;

  @override
  State<CloudyCodeSelection> createState() => _CloudyCodeSelectionState();
}

class _CloudyCodeSelectionState extends State<CloudyCodeSelection> {
  final _Selection _selection = _Selection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer(
    delegate: _selection..of = widget,
    child: widget.child,
  );
}

class _Selection extends StaticSelectionContainerDelegate
    with CloudyHoldsWords {
  late CloudyCodeSelection of;

  @override
  SelectedContent? getSelectedContent() {
    final code = of.code;
    if (code == null) {
      final parts = [
        for (final part in selectables) ?part.getSelectedContent()?.plainText,
      ];
      if (parts.isEmpty) return null;
      final all = parts.join('\n');
      return SelectedContent(plainText: of.drawn ? cloudyUndrawn(all) : all);
    }
    int? from;
    var to = 0;
    for (final (i, row) in selectables.indexed) {
      final range = cloudySelectedIn(row);
      if (range == null || i >= of.places.length) continue;
      final (:start, :blanks, :holds) = of.places[i];
      int real(int shown) => shown - holds.where((at) => at < shown).length;
      final low = real(math.min(range.startOffset, range.endOffset));
      final high = real(math.max(range.startOffset, range.endOffset));
      if (low == high) continue;
      from ??= code.before(low == 0 ? start : start + blanks + low);
      to = code.after(start + blanks + high);
    }
    if (from == null) return null;
    // The sign that stands for a blank line is none of the code.
    to = to.clamp(from, code.text.length);
    return SelectedContent(plainText: code.text.substring(from, to));
  }
}
