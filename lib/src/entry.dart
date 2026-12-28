// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One entry of a list a person picks from: the menu's, the select's and a list
// of choices share it, so all of them read alike.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/moving.dart'
    show CloudyTileSpot, CloudyTileTrack;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thumb_row.dart' show CloudyPickFeedback;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The entries of a list share one light. A finger or a pointer borrows it
/// without changing the picked words. Internal.
class CloudyEntries extends StatefulWidget {
  /// The rows in [children], with [picked] selected, if any.
  const CloudyEntries({
    required this.children,
    super.key,
    this.ids,
    this.picked,
    this.slides = true,
  });

  /// The entries and any cuts between them.
  final List<Widget> children;

  /// The identity of each child, cuts included.
  final List<Object>? ids;

  /// The selected entry, counting only entries.
  final int? picked;

  /// Off for a list on the page, where a finger scrolls the page.
  final bool slides;

  @override
  State<CloudyEntries> createState() => _CloudyEntriesState();
}

class _CloudyEntriesState extends State<CloudyEntries>
    with SingleTickerProviderStateMixin {
  int? _finger;
  int? _mouse;
  Object _rows = Object();

  // The previous list is only a picture. Keeping the actual controls for a
  // fade would let them keep the same focus nodes and keys as their heirs.
  final GlobalKey _picture = GlobalKey();
  late final _change = CloudyGlide(vsync: this, value: 1)..addListener(_done);
  ui.Image? _old;

  void _done() {
    if (_change.moving || _old == null) return;
    cloudyOutOfBuild(() {
      if (!mounted || _change.moving) return;
      _old?.dispose();
      setState(() => _old = null);
    });
  }

  @override
  void didUpdateWidget(CloudyEntries oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(widget.ids, oldWidget.ids)) return;
    _rows = Object();
    _finger = _mouse = null;
    final box = _picture.currentContext?.findRenderObject();
    if (box is! _RenderListPicture || !box.hasSize || box.size.isEmpty) return;
    final view = View.of(context);
    final inverse = Matrix4.tryInvert(box.getTransformTo(null));
    if (inverse == null) return;
    final visible = MatrixUtils.transformRect(
      inverse,
      Offset.zero & (view.physicalSize / view.devicePixelRatio),
    ).intersect(Offset.zero & box.size);
    if (visible.isEmpty) return;
    final image = box.take(visible, view.devicePixelRatio);
    if (image == null) return;
    _old?.dispose();
    _old = image;
    _bounds = visible;
    _change
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  Rect _bounds = Rect.zero;

  @override
  void dispose() {
    _old?.dispose();
    _change.dispose();
    super.dispose();
  }

  void _over(int index, {required bool over, required bool touch}) {
    final was = touch ? _finger : _mouse;
    if (!mounted || (over ? was == index : was != index)) return;
    final now = over ? index : null;
    setState(() {
      if (touch) {
        _finger = now;
      } else {
        _mouse = now;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final ground = CloudyGround.maybeOf(context);
    final track = CloudyTileTrack(
      picked: _finger ?? _mouse ?? widget.picked,
      ids: widget.ids,
      fill: CloudyToneFills.of(
        CloudyTone.chosen,
        p,
        nested: ground?.nested ?? false,
      ).rest,
      corners: ground == null ? CloudyRadii.allBlock : CloudyRadii.allNested,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.children,
      ),
    );
    final list = _ListPicture(
      key: _picture,
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: widget.slides ? Clip.none : Clip.hardEdge,
        children: [
          CloudyFade(
            on: _change,
            shows: () => _change.value,
            there: () => _change.value > 0.5,
            child: track,
          ),
          if (_old case final old?)
            Positioned.fromRect(
              rect: _bounds,
              child: IgnorePointer(
                child: CloudyFade(
                  on: _change,
                  shows: () => 1 - 2 * _change.value,
                  child: RawImage(image: old, fit: BoxFit.fill),
                ),
              ),
            ),
        ],
      ),
    );
    return widget.slides
        ? CloudySlideList(rows: () => _rows, child: list)
        : list;
  }
}

class _ListPicture extends SingleChildRenderObjectWidget {
  const _ListPicture({required super.child, super.key});

  @override
  _RenderListPicture createRenderObject(BuildContext context) =>
      _RenderListPicture();
}

class _RenderListPicture extends RenderRepaintBoundary {
  ui.Image? take(Rect visible, double ratio) =>
      (layer as OffsetLayer?)?.toImageSync(visible, pixelRatio: ratio);
}

/// The drawing before the words of an entry. Internal.
class CloudyEntryMark extends StatelessWidget {
  /// Draws [child] in [colour].
  const CloudyEntryMark({required this.colour, required this.child, super.key});

  /// The colour of an icon in it.
  final Color colour;

  /// The drawing; one that is larger is drawn smaller.
  final Widget child;

  @override
  Widget build(BuildContext context) => IconTheme(
    data: IconThemeData(color: colour, size: CloudyEntry.drawing),
    child: SizedBox.square(
      dimension: CloudyEntry.drawing,
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    ),
  );
}

/// An entry: a drawing, a name and what it means. Internal.
class CloudyEntry extends StatelessWidget {
  /// An entry reading [label].
  const CloudyEntry({
    required this.label,
    required this.onPressed,
    required this.spot,
    super.key,
    this.rowKey,
    this.semanticLabel,
    this.note,
    this.noteAtEnd = false,
    this.leading,
    this.danger = false,
    this.picked = false,
    this.active = false,
    this.role,
    this.button,
    this.checked,
    this.selected,
    this.inGroup = false,
    this.focusNode,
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

  /// The drawing before it. An empty box keeps this column for a neighbour.
  final Widget? leading;

  /// Whether it cannot be undone.
  final bool danger;

  /// Whether it is the picked one.
  final bool picked;

  /// Its place in the list, cuts excluded.
  final int spot;

  /// Whether the keys stand on it.
  final bool active;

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

  @override
  Widget build(BuildContext context) {
    final list = context.findAncestorStateOfType<_CloudyEntriesState>()!;
    final p = CloudyTokens.of(context).palette;
    final enabled = onPressed != null;
    final note = this.note;
    final colour = !enabled
        ? p.textDisabled
        : danger
        ? p.dangerText
        : p.text;
    final name = CloudySwap(
      state: label,
      inTurn: true,
      focus: false,
      child: CloudyGlideBuilder(
        to: enabled && !danger && picked ? 1 : 0,
        moves: false,
        builder: (context, share, _) => CloudyOwnWay(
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
      ),
    );
    final meaning = CloudySwap(
      state: note,
      inTurn: true,
      focus: false,
      child: note == null
          ? null
          : CloudyOwnWay(
              note,
              style: CloudyType.note.copyWith(
                color: enabled ? p.text4 : p.textDisabled,
              ),
            ),
    );
    final lines = note == null || noteAtEnd ? 1 : 2;
    final tall = lines == 1 ? CloudyControls.row : CloudyControls.rowMenuNoted;
    final line = Row(
      spacing: CloudySpace.inset,
      children: [
        if (leading case final leading?)
          CloudyEntryMark(
            colour: enabled && !danger ? p.text3 : colour,
            child: leading,
          ),
        Expanded(
          child: noteAtEnd
              ? Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: CloudySpace.inset,
                  children: [name, if (note != null) meaning],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [name, meaning],
                ),
        ),
      ],
    );
    final spoken = semanticLabel ?? (note == null ? label : '$label, $note');
    final onPage = CloudyGround.maybeOf(context) == null;
    final round = onPage ? CloudyRadii.allBlock : CloudyRadii.allNested;
    // The light keeps close to the words: as high as a button round one line,
    // and with less air round two, which fill more of it.
    final inset = EdgeInsets.symmetric(
      horizontal: onPage ? 0 : CloudySpace.loose / 2,
      vertical: lines == 1 ? CloudySpace.loose : CloudySpace.loose / 2,
    );
    final content = CloudyTileSpot(
      index: spot,
      inset: inset,
      child: CloudySwap(
        room: CloudySwapRoom.glides,
        focus: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: tall),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: CloudySpace.handle,
              vertical: inset.top + CloudySpace.nested,
            ),
            child: Center(heightFactor: 1, child: line),
          ),
        ),
      ),
    );
    void press() {
      if (checked != null && !inGroup ||
          !picked && (inGroup || selected != null)) {
        cloudySelectionTick(context);
      }
      onPressed!();
    }

    // A route pushed by the callback must grow out of the release row just
    // as it does on a keyboard press. Stop before any nested checkbox. A finger
    // that was felt to come to the row is not felt again as it lets go.
    void pick({required bool felt}) {
      CloudyOpener? opener;
      void find(Element element) {
        if (opener != null) return;
        if (element case StatefulElement(:final CloudyOpener state)) {
          opener = state;
        } else {
          element.visitChildren(find);
        }
      }

      context.visitChildElements(find);
      if (opener case final row?) {
        CloudyOpener.pressing(row, felt ? onPressed! : press);
      }
    }

    return CloudySlideRow(
      onOver: ({required over, required felt}) {
        if (felt) cloudySelectionTick(context);
        list._over(spot, over: over, touch: true);
      },
      lit: () => list._finger == spot,
      onPick: enabled ? pick : null,
      child: MouseRegion(
        onEnter: enabled
            ? (_) => list._over(spot, over: true, touch: false)
            : null,
        onExit: (_) => list._over(spot, over: false, touch: false),
        child: cloudyFocusRing(
          focused: active,
          color: p.focusRing,
          radius: CloudyRadii.nested,
          corners: round,
          offset: -2,
          inset: inset,
          child: CloudyPressable(
            key: rowKey,
            onPressed: enabled ? press : null,
            semanticLabel: spoken,
            pressedFill: const Color(0x00000000),
            corners: round,
            groundInset: inset,
            role: role,
            button: button,
            checked: checked,
            selected: selected,
            inMutuallyExclusiveGroup: inGroup,
            focusNode: focusNode,
            // Where no finger slides over the rows, the light comes to the one
            // it holds all the same, and goes home when that moves on.
            child: list.widget.slides
                ? content
                : CloudyPickFeedback(
                    onDown: enabled
                        ? (down) => list._over(spot, over: down, touch: true)
                        : null,
                    builder: (context, _) => content,
                  ),
          ),
        ),
      ),
    );
  }
}
