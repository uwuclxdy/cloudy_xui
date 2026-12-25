// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The keyboard in a data table that scrolls sideways: what the focus goes to
// comes into sight, and a row on its way out lets go of it. Internal:
// data_table.dart builds with it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/table_frame.dart';
import 'package:cloudy_xui/src/table_rows.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Follows the focus for a table that scrolls with [scroll].
///
/// The SDK's traversal reads "visible at the end" as a side of the screen and
/// takes the wrong one in a scroller that runs to the left, where Tab then
/// never scrolls. A scroller inside a cell is left to the SDK. Focus that a
/// pointer gave moves nothing.
class CloudyTableReach {
  /// Follows it until [dispose].
  CloudyTableReach(this.scroll) {
    FocusManager.instance.addListener(_follow);
    HardwareKeyboard.instance.addHandler(_key);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  /// The table's scroll.
  final ScrollController scroll;

  /// Whether a key was the last thing pressed.
  bool _byKey = false;

  /// Stops.
  void dispose() {
    FocusManager.instance.removeListener(_follow);
    HardwareKeyboard.instance.removeHandler(_key);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
  }

  bool _key(KeyEvent event) {
    if (event is! KeyUpEvent) _byKey = true;
    return false;
  }

  void _pointer(PointerEvent event) {
    if (event is PointerDownEvent) _byKey = false;
  }

  /// Takes the focus from a row that leaves, where a key would still reach it;
  /// whether it did.
  bool drop() {
    final focus = FocusManager.instance.primaryFocus;
    final cell = focus?.context
        ?.findAncestorRenderObjectOfType<RenderCloudyTableCell>();
    if (cell == null || !cell.leaving) return false;
    focus!.unfocus();
    return true;
  }

  void _follow() {
    if (drop() || !_byKey) return;
    final manager = FocusManager.instance;
    if (manager.highlightMode != FocusHighlightMode.traditional) return;
    final context = manager.primaryFocus?.context;
    final target = context?.findRenderObject();
    if (context == null ||
        target is! RenderBox ||
        !target.attached ||
        !target.hasSize) {
      return;
    }
    final position = _positionOver(context);
    if (position == null || !position.hasContentDimensions) return;
    final port = _portOver(target, position);
    if (port == null) return;
    final atStart = port.getOffsetToReveal(target, 0).offset;
    final atEnd = port.getOffsetToReveal(target, 1).offset;
    // The nearer edge; one wider than the table shows its beginning.
    final nearest = atEnd > atStart
        ? atStart
        : math.min(math.max(position.pixels, atEnd), atStart);
    final to = math.min(
      math.max(nearest, position.minScrollExtent),
      position.maxScrollExtent,
    );
    if (to != position.pixels) position.jumpTo(to);
  }

  ScrollPosition? _positionOver(BuildContext context) {
    var over = Scrollable.maybeOf(context, axis: Axis.horizontal);
    while (over != null && !scroll.positions.contains(over.position)) {
      over = Scrollable.maybeOf(over.context, axis: Axis.horizontal);
    }
    return over?.position;
  }

  static RenderCloudyTableViewport? _portOver(
    RenderObject target,
    ScrollPosition position,
  ) {
    for (RenderObject? at = target; at != null; at = at.parent) {
      if (at is RenderCloudyTableViewport && identical(at.offset, position)) {
        return at;
      }
    }
    return null;
  }
}
