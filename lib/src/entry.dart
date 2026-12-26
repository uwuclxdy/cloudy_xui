// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One entry of a list a person picks from: the menu's, the select's and a list
// of choices share it, so all of them read alike.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show CloudyTileSpot;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/tab_light.dart' show cloudyPressBesideLight;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// An entry: a drawing, a name, what it means, and what stands at its end. The
/// picked one lies on a tile with its name in the accent, or on the one tile of
/// a `CloudyTileTrack` that glides to it, as [spot] says; [active] is the one
/// the keys stand on while focus stays elsewhere. Internal.
class CloudyEntry extends StatelessWidget {
  /// An entry reading [label].
  const CloudyEntry({
    required this.label,
    required this.onPressed,
    super.key,
    this.rowKey,
    this.semanticLabel,
    this.note,
    this.noteAtEnd = false,
    this.leading,
    this.trailing,
    this.danger = false,
    this.picked = false,
    this.spot,
    this.active = false,
    this.held = false,
    this.role,
    this.button,
    this.checked,
    this.selected,
    this.inGroup = false,
    this.focusNode,
    this.autofocus = false,
  });

  /// The key of what is pressed, inside the tile.
  final Key? rowKey;

  /// How large the drawing before the name is.
  static const double drawing = 18;

  /// Its name.
  final String label;

  /// Runs on a tap, Enter and Space; null when it cannot be used now.
  final VoidCallback? onPressed;

  /// What a screen reader says; [label] and [note] when null.
  final String? semanticLabel;

  /// What it means.
  final String? note;

  /// Whether [note] stands at the end of the line instead of under [label]; it
  /// goes under it where the line has no room.
  final bool noteAtEnd;

  /// The drawing before it.
  final Widget? leading;

  /// What stands at its end.
  final Widget? trailing;

  /// Whether it cannot be undone.
  final bool danger;

  /// Whether it is the picked one.
  final bool picked;

  /// Its place under the `CloudyTileTrack` that lays the tile; null brings a
  /// tile of its own.
  final int? spot;

  /// Whether the keys stand on it.
  final bool active;

  /// Whether a finger is on it that went down elsewhere: it looks pressed.
  final bool held;

  /// See [CloudyPressable.role].
  final SemanticsRole? role;

  /// See [CloudyPressable.button].
  final bool? button;

  /// See [CloudyPressable.checked].
  final bool? checked;

  /// See [CloudyPressable.selected].
  final bool? selected;

  /// See [CloudyPressable.inMutuallyExclusiveGroup].
  final bool inGroup;

  /// See [CloudyPressable.focusNode].
  final FocusNode? focusNode;

  /// See [CloudyPressable.autofocus].
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final enabled = onPressed != null;
    final spot = this.spot;
    final tile = enabled && (picked || active);
    final note = this.note;
    final Color colour;
    if (!enabled) {
      colour = p.textDisabled;
    } else {
      colour = danger ? p.dangerText : p.text;
    }
    // Its colour comes and goes with the tile under it.
    final name = CloudyGlideBuilder(
      to: enabled && !danger && picked ? 1 : 0,
      moves: false,
      builder: (context, share, _) => Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: CloudyType.row.copyWith(
          color: cloudyOklabLerp(
            colour,
            CloudyMix.accentLabel(p),
            share.clamp(0, 1),
            p.declared,
          ),
        ),
      ),
    );
    final meaning = note == null
        ? null
        : Text(
            note,
            style: CloudyType.note.copyWith(
              color: enabled ? p.text4 : p.textDisabled,
            ),
          );
    final tall = note == null || noteAtEnd
        ? CloudyControls.row
        : CloudyControls.rowMenuNoted;
    const inside = EdgeInsets.symmetric(
      horizontal: CloudySpace.inset,
      vertical: CloudySpace.between,
    );
    final line = Row(
      spacing: CloudySpace.inset,
      children: [
        if (leading case final leading?)
          IconTheme(
            data: IconThemeData(
              color: !enabled
                  ? p.textDisabled
                  : danger
                  ? p.dangerText
                  : p.text3,
              size: drawing,
            ),
            child: _DrawingPlace(child: leading),
          ),
        Expanded(
          child: noteAtEnd && meaning != null
              ? Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: CloudySpace.inset,
                      ),
                      child: name,
                    ),
                    meaning,
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [name, ?meaning],
                ),
        ),
        ?trailing,
      ],
    );
    final spoken = semanticLabel ?? (note == null ? label : '$label, $note');
    // Two of them stand 4px from each other, the picked one and the one under a
    // finger too, and as far again from what the panel round them keeps. On the
    // page their sides are those of the blocks.
    final onPage = CloudyGround.maybeOf(context) == null;
    final round = onPage ? CloudyRadii.allBlock : CloudyRadii.allNested;
    final inset = EdgeInsets.symmetric(
      horizontal: onPage ? 0 : CloudySpace.loose / 2,
      vertical: CloudySpace.loose / 2,
    );
    // A ring where the keys stand, a veil where a finger does that went down
    // elsewhere.
    Widget marked(Widget row) => CustomPaint(
      foregroundPainter: held
          ? _Veil(p.ink.withValues(alpha: _held), round, inset)
          : null,
      child: cloudyFocusRing(
        focused:
            active &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
        color: p.focusRing,
        radius: CloudyRadii.nested,
        corners: round,
        offset: -2,
        inset: inset,
        child: row,
      ),
    );
    if (spot != null) {
      final row = CloudyPressable(
        key: rowKey,
        onPressed: onPressed,
        semanticLabel: spoken,
        fill: tile && !picked
            ? CloudyToneFills.of(
                CloudyTone.chosen,
                p,
                nested: CloudyGround.maybeOf(context)?.nested ?? false,
              ).rest
            : null,
        pressedFill: cloudyPressBesideLight(p),
        corners: round,
        groundInset: inset,
        role: role,
        button: button,
        checked: checked,
        selected: selected,
        inMutuallyExclusiveGroup: inGroup,
        focusNode: focusNode,
        autofocus: autofocus,
        child: CloudyTileSpot(
          index: spot,
          inset: inset,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: tall),
            child: Padding(
              padding: inside,
              child: Center(heightFactor: 1, child: line),
            ),
          ),
        ),
      );
      return marked(row);
    }
    return marked(
      CloudyBlockRow.pressable(
        tone: tile ? CloudyTone.chosen : null,
        key: rowKey,
        onPressed: onPressed,
        semanticLabel: spoken,
        minHeight: tall,
        role: role,
        button: button,
        checked: checked,
        selected: selected,
        inMutuallyExclusiveGroup: inGroup,
        groundInset: inset,
        focusNode: focusNode,
        autofocus: autofocus,
        child: line,
      ),
    );
  }

  static const double _held = 0.08;
}

/// A veil over an entry's ground.
class _Veil extends CustomPainter {
  const _Veil(this.color, this.corners, this.inset);

  final Color color;
  final BorderRadius corners;
  final EdgeInsets inset;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    corners.toRRect(inset.deflateRect(Offset.zero & size)),
    Paint()..color = color,
  );

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Veil old) =>
      old.color != color || old.corners != corners || old.inset != inset;
}

/// The place of the drawing before a name. One that is a little wider than the
/// others, as a mark that grows with the text, stands out of it at both sides:
/// the names stay under each other.
class _DrawingPlace extends SingleChildRenderObjectWidget {
  const _DrawingPlace({required super.child});

  @override
  _RenderDrawingPlace createRenderObject(BuildContext context) =>
      _RenderDrawingPlace();
}

class _RenderDrawingPlace extends RenderShiftedBox {
  _RenderDrawingPlace() : super(null);

  // Half of the room on either side stays free.
  static const double _out = CloudySpace.inset;

  double _wide(double own) => math.max(CloudyEntry.drawing, own - _out);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _wide(super.computeMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _wide(super.computeMaxIntrinsicWidth(height));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final own = child!.getDryLayout(constraints.loosen());
    return constraints.constrain(Size(_wide(own.width), own.height));
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(_wide(child.size.width), child.size.height),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - child.size.width) / 2,
      (size.height - child.size.height) / 2,
    );
  }
}
