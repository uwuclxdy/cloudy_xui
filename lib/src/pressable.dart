// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The press of the phone look, one rule for everything that can be pressed:
//
// - What has a ground at rest keeps it: under a finger it goes one tone up,
//   draws in by the same 2px on every side and rounds off where it is cut from
//   its neighbours. So a row comes loose from its block.
// - A row without its own ground lights its whole place. Only the outside
//   corners of a run are round. A pick, copy row or heading on a shared
//   ground lights that way too. A sign keeps its 40px, 36px in a row.
// - One tone up is as far as one surface from the next, on any ground.
// - What is written on it never moves.
// - A mouse shows the same ground in the same place, a little fainter, and the
//   keyboard's ring goes round it.
//
// A part whose tone or place in its block changes goes over into the new one.
// The pointer, the keyboard, the semantics and the touch ring are
// CloudyPress's; this file adds how it looks, and what a page needs to grow out
// of it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/menu.dart'
    show CloudyMenuEntry, CloudyPartMenu, cloudyOpens;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/panel_rows.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The press the package's own parts build on. An app's `CloudyPressable` is
/// the one in app_rows.dart, which says what it is for. Internal.
class CloudyPressable extends StatefulWidget {
  /// Makes [child] pressable.
  const CloudyPressable({
    required this.semanticLabel,
    required this.child,
    super.key,
    this.onPressed,
    this.menu,
    this.panel,
    this.id,
    this.fill,
    this.pressedFill,
    this.corners = CloudyRadii.allNested,
    this.pressedCorners,
    this.semanticValue,
    this.busy = false,
    this.link = false,
    this.toggled,
    this.checked,
    this.mixed,
    this.selected,
    this.expanded,
    this.inMutuallyExclusiveGroup = false,
    this.button,
    this.role,
    this.cursor = SystemMouseCursors.click,
    this.touchBand = EdgeInsets.zero,
    this.groundInset = EdgeInsets.zero,
    this.childCovers = false,
    this.focusNode,
    this.autofocus = false,
    this.listed,
  }) : assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyPressable: a press does one thing; give it onPressed, menu or '
         'panel',
       ),
       _ringInside = false,
       _drawsIn = true,
       _picked = false;

  // A row's: its outside belongs to its neighbours, so the ring lies inside.
  const CloudyPressable._row({
    required this.onPressed,
    required this.menu,
    required this.panel,
    required this.semanticLabel,
    required this.child,
    required this.id,
    required this.fill,
    required this.pressedFill,
    required this.corners,
    required this.pressedCorners,
    required this._drawsIn,
    required this.semanticValue,
    required this.busy,
    required this.link,
    required this.toggled,
    required this.checked,
    required this.mixed,
    required this.selected,
    required this.expanded,
    required this.inMutuallyExclusiveGroup,
    required this.button,
    required this.role,
    required this.cursor,
    required this.groundInset,
    required this.focusNode,
    required this.autofocus,
    required this.listed,
    required this._picked,
  }) : touchBand = EdgeInsets.zero,
       childCovers = false,
       _ringInside = true;

  /// Runs on a tap, on Enter and on Space. With neither this nor a [menu] nor a
  /// [panel] it is off: no press, no focus, and a screen reader hears that it
  /// is off.
  final VoidCallback? onPressed;

  /// The rows of the menu a press opens, in the place of [onPressed]: see
  /// `CloudyMenuEntry`. One without a row switches it off.
  final List<CloudyMenuEntry>? menu;

  /// Builds what stands in the small panel a press opens, in the place of
  /// [onPressed]: see `CloudyButton.panel`.
  final WidgetBuilder? panel;

  /// What a screen reader calls it; null reads out what [child] says.
  final String? semanticLabel;

  /// Its look inside its edge.
  final Widget child;

  /// What a page finds it by, its own [menu] or [panel] needing none: a
  /// `CloudyPageRoute` whose `from` equals it grows out of this and closes back
  /// into whatever carries the same [id] by then. The id of the thing shown,
  /// never a position in a list. A page opened again while it still closes
  /// keeps its state by it, so a button that opens a new thing each time gives
  /// the page a key with that thing's own id.
  final Object? id;

  /// Its fill at rest; null shows what it lies on.
  final Color? fill;

  /// Its fill under a finger; null is one tone up from [fill], or with none
  /// from what it lies on.
  final Color? pressedFill;

  /// Its corners at rest.
  final BorderRadius corners;

  /// Its corners under a finger; null keeps [corners].
  final BorderRadius? pressedCorners;

  /// The value a screen reader says after the label.
  final String? semanticValue;

  /// Busy with the last press: it keeps focus and its enabled look, and fires
  /// nothing.
  final bool busy;

  /// Whether it is a link: announced as one, and Space does not fire it.
  final bool link;

  /// A switch's state; set, it is announced as a switch.
  final bool? toggled;

  /// A checkbox's or a radio's state.
  final bool? checked;

  /// Whether a checkbox stands for some of its rows, not all; said instead of
  /// [checked].
  final bool? mixed;

  /// Whether it is the picked one of several.
  final bool? selected;

  /// Whether what it opens is open.
  final bool? expanded;

  /// Whether one of its group is always on.
  final bool inMutuallyExclusiveGroup;

  /// Whether it is announced as a button. Null decides by the rest: it is one
  /// unless it is a link, has a state of its own ([toggled], [checked],
  /// [mixed]) or a [role]. A tab and a segment say false and [selected].
  final bool? button;

  /// Its role where no state says it, as a menu entry's; in place of a
  /// button's.
  final SemanticsRole? role;

  /// The mouse cursor over it while it can be pressed.
  final MouseCursor cursor;

  /// How much of its outer edge only a finger reaches: its look and a mouse
  /// stay inside this.
  final EdgeInsets touchBand;

  /// How far inside its box its ground lies, without moving [child].
  final EdgeInsetsGeometry groundInset;

  /// Whether [child] hides its ground, as a picture does: a press then shows as
  /// a veil over it.
  final bool childCovers;

  /// Its focus node; it makes its own when null.
  final FocusNode? focusNode;

  /// Whether it takes focus when it appears.
  final bool autofocus;

  /// Of the package's own; an app has no use for it.
  // What it is to a panel that lists it as one of its rows; null for a part of
  // ours, which is none.
  @internal
  final CloudyListed? listed;

  final bool _ringInside;
  final bool _drawsIn;
  final bool _picked;

  @override
  State<CloudyPressable> createState() => _CloudyPressableState();
}

/// A full-width press whose parent clips the block's corners. Its focus
/// ring has to stay inside the row as well. Internal.
class CloudyRowPress extends CloudyPressable {
  /// Lights the whole row without giving it a ground at rest.
  const CloudyRowPress({
    required super.onPressed,
    required super.semanticLabel,
    required super.child,
    super.expanded,
    super.pressedFill,
    super.corners = BorderRadius.zero,
    super.key,
  });
}

class _CloudyPressableState extends State<CloudyPressable>
    implements CloudyOpener {
  final GlobalKey _look = GlobalKey(debugLabel: 'CloudyPressable look');
  late final GlobalKey _row = GlobalKey(debugLabel: 'CloudyPressable row');
  FocusNode? _ownFocus;
  List<ModalRoute<Object?>>? _routes;

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    CloudyOpener.join(this);
  }

  @override
  void didUpdateWidget(CloudyPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _render?.markNeedsPaint();
  }

  @override
  void deactivate() {
    CloudyOpener.leave(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _routes = null;
    CloudyOpener.join(this);
  }

  @override
  void dispose() {
    CloudyOpener.leave(this);
    _ownFocus?.dispose();
    super.dispose();
  }

  _RenderLook? get _render =>
      _look.currentContext?.findRenderObject() as _RenderLook?;

  // The row of a panel it is, where the light of the panel is its ground; null
  // where it has its own.
  RenderCloudyPanelRow? get _lent {
    final row = _row.currentContext?.findRenderObject();
    final bare = (widget.fill?.a ?? 0) == 0;
    return row is RenderCloudyPanelRow && row.lent(bare: bare) ? row : null;
  }

  @override
  Object? get id => widget.id;

  // Read when an opening asks, not in every build: a part would rebuild on
  // each change of its route otherwise.
  @override
  List<ModalRoute<Object?>> get routes =>
      _routes ??= CloudyOpener.routesAround(context);

  @override
  final Map<Object, RenderCloudyHero> heroes = {};

  @override
  RenderBox? get box => _render;

  @override
  Rect get look => _render!.look;

  // A part with no fill of its own shows what it lies on, and a page that
  // grows out of it is never see-through.
  @override
  Color get fill => Color.alphaBlend(
    _lent?.fillNow ?? _render!.fillNow,
    CloudyGround.under(context, CloudyTokens.of(context).palette),
  );

  @override
  BorderRadius get corners => _render?.cornersNow ?? widget.corners;

  @override
  void paintContent(PaintingContext context, Offset offset) =>
      _render?.paintContent(context, offset);

  @override
  void awayChanged() {
    _render?.markNeedsPaint();
    for (final hero in heroes.values) {
      hero.markNeedsPaint();
    }
  }

  // What a press does, as it was built last.
  VoidCallback? _press;

  @override
  void press() {
    if (!widget.busy) _press?.call();
  }

  void _fire() => CloudyOpener.pressing(this, press);

  // Over a picture a tone reads weaker than on an even ground.
  static const double _veil = 0.16;

  @override
  Widget build(BuildContext context) => CloudyPartMenu(
    menu: widget.menu,
    panel: widget.panel,
    onPressed: widget.onPressed,
    enabled: !widget.busy,
    semanticLabel: widget.semanticLabel,
    opener: this,
    builder: _part,
  );

  Widget _part(BuildContext context, VoidCallback? onPressed) {
    _press = onPressed;
    final p = CloudyTokens.of(context).palette;
    final fill = widget.fill ?? const Color(0x00000000);
    final up =
        widget.pressedFill ??
        (fill.a == 0
            ? CloudyGround.up(context, p)
            : cloudyOneUp(fill, p.ink, p));
    final inset = widget.groundInset.resolve(Directionality.maybeOf(context));
    // Round a ground that lies inside its place the ring would run over the
    // edge of that place: it lies on the ground's own edge there.
    final ringInside =
        widget._ringInside ||
        widget is CloudyRowPress ||
        inset != EdgeInsets.zero;
    final button =
        widget.button ??
        (!widget.link &&
            widget.toggled == null &&
            widget.checked == null &&
            widget.mixed == null &&
            widget.role == null);
    final listed = widget.listed;
    final list =
        listed == null ||
            widget.childCovers ||
            fill.a > 0 && !widget._ringInside
        ? null
        : CloudyPanelRows.around(context);
    final press = CloudySmallTargets(
      child: CloudyPress(
        onPressed: onPressed == null ? null : _fire,
        focusNode: _focus,
        semanticLabel: widget.semanticLabel,
        semanticValue: widget.semanticValue,
        autofocus: widget.autofocus,
        busy: widget.busy,
        squash: false,
        button: button,
        link: widget.link,
        toggled: widget.toggled,
        checked: widget.checked,
        mixed: widget.mixed,
        selected: widget.selected,
        expanded: widget.expanded,
        inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
        role: widget.role,
        cursor: widget.cursor,
        touchBand: widget.touchBand,
        builder:
            (context, {required hovered, required pressed, required focused}) {
              final lent = focused ? _lent : null;
              final inside = ringInside || lent != null;
              return Padding(
                padding: widget.touchBand,
                child: cloudyFocusRing(
                  focused: focused,
                  color: p.focusRing,
                  radius: CloudyRadii.nested,
                  corners: widget.corners,
                  cornersAtPaint:
                      lent != null ||
                          focused && widget._ringInside && fill.a == 0
                      ? () => corners
                      : null,
                  offset: inside ? -2 : 3,
                  keyline: inside ? null : p.bg,
                  inset: lent?.inset ?? inset,
                  child: _Sinking(
                    lookKey: _look,
                    opener: this,
                    pressed: pressed,
                    hovered: hovered,
                    crosses: widget._ringInside,
                    drawsIn: widget._drawsIn,
                    veil: widget.childCovers
                        ? p.ink.withValues(alpha: _veil)
                        : null,
                    ground: _Ground(fill, up, widget.corners, inset),
                    loose: widget.pressedCorners ?? widget.corners,
                    palette: p,
                    child: CloudyOpenerScope(opener: this, child: widget.child),
                  ),
                ),
              );
            },
      ),
    );
    if (listed == null || list == null) return press;
    return CloudyPanelRow(
      key: _row,
      list: list,
      opener: this,
      listed: (
        what: listed.what ?? widget.key ?? widget.id ?? widget.semanticLabel,
        noted: listed.noted,
        leads: listed.leads,
      ),
      live: onPressed != null && !widget.busy,
      wide: !widget._ringInside,
      picked: widget._picked,
      child: press,
    );
  }
}

/// The row the package's own parts build on. An app's `CloudyBlockRow` is the
/// one in app_rows.dart, which says what it is for. Internal.
class CloudyBlockRow extends StatelessWidget {
  /// A row that is not pressed.
  const CloudyBlockRow({
    required this.child,
    super.key,
    this.tone,
    this.minHeight = CloudyControls.row,
    this.padding = _padding,
    this.listed,
  }) : _pressable = false,
       onPressed = null,
       menu = null,
       panel = null,
       semanticLabel = null,
       id = null,
       semanticValue = null,
       busy = false,
       link = false,
       toggled = null,
       checked = null,
       mixed = null,
       selected = null,
       expanded = null,
       inMutuallyExclusiveGroup = false,
       button = null,
       role = null,
       cursor = MouseCursor.defer,
       groundInset = null,
       drawsIn = false,
       focusNode = null,
       autofocus = false;

  /// A row a finger presses: [CloudyPressable]'s press, in the row's shape.
  const CloudyBlockRow.pressable({
    required this.semanticLabel,
    required this.child,
    super.key,
    this.onPressed,
    this.menu,
    this.panel,
    this.tone,
    this.minHeight = CloudyControls.row,
    this.padding = _padding,
    this.id,
    this.semanticValue,
    this.busy = false,
    this.link = false,
    this.toggled,
    this.checked,
    this.mixed,
    this.selected,
    this.expanded,
    this.inMutuallyExclusiveGroup = false,
    this.button,
    this.role,
    this.cursor = SystemMouseCursors.click,
    this.groundInset,
    this.drawsIn = true,
    this.focusNode,
    this.autofocus = false,
    this.listed,
  }) : assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyBlockRow: a press does one thing; give it onPressed, menu or '
         'panel',
       ),
       _pressable = true;

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: CloudySpace.inset,
    vertical: 8,
  );

  /// Its content; a text and what stands beside it, in a `Row`.
  final Widget child;

  /// What it says by itself, apart from the rest of its block: the picked
  /// one of several. Null is its block's tone, and no ground of its own
  /// outside one.
  final CloudyTone? tone;

  /// Its least height, one of [CloudyControls]' rows; larger text grows it.
  final double minHeight;

  /// The space round [child].
  final EdgeInsetsGeometry padding;

  final bool _pressable;

  /// See [CloudyPressable.onPressed].
  final VoidCallback? onPressed;

  /// See [CloudyPressable.menu].
  final List<CloudyMenuEntry>? menu;

  /// See [CloudyPressable.panel].
  final WidgetBuilder? panel;

  /// See [CloudyPressable.semanticLabel]: everything the row says, since a
  /// screen reader hears this in place of its texts. Null reads those out.
  final String? semanticLabel;

  /// See [CloudyPressable.id].
  final Object? id;

  /// See [CloudyPressable.semanticValue].
  final String? semanticValue;

  /// See [CloudyPressable.busy].
  final bool busy;

  /// See [CloudyPressable.link].
  final bool link;

  /// See [CloudyPressable.toggled].
  final bool? toggled;

  /// See [CloudyPressable.checked].
  final bool? checked;

  /// See [CloudyPressable.mixed].
  final bool? mixed;

  /// See [CloudyPressable.selected].
  final bool? selected;

  /// See [CloudyPressable.expanded].
  final bool? expanded;

  /// See [CloudyPressable.inMutuallyExclusiveGroup].
  final bool inMutuallyExclusiveGroup;

  /// See [CloudyPressable.button].
  final bool? button;

  /// See [CloudyPressable.role].
  final SemanticsRole? role;

  /// See [CloudyPressable.cursor].
  final MouseCursor cursor;

  /// Whether a row with a tone comes loose under a finger. Without a tone
  /// the row always lights in place.
  final bool drawsIn;

  /// See [CloudyPressable.groundInset]. Null fills the row's whole place.
  final EdgeInsetsGeometry? groundInset;

  /// See [CloudyPressable.focusNode].
  final FocusNode? focusNode;

  /// See [CloudyPressable.autofocus].
  final bool autofocus;

  /// Of the package's own; an app has no use for it.
  @internal
  final CloudyListed? listed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // The list of a panel it is a row of: its ground is that list's light, its
    // room a menu row's.
    final list = listed == null || !_pressable
        ? null
        : CloudyPanelRows.around(context);
    final row = list == null
        ? null
        : (
            what: listed!.what ?? key ?? id ?? semanticLabel,
            // However many lines one text takes, it is no name with a note.
            noted: listed!.noted ?? (child is Text ? false : null),
            leads: listed!.leads,
          );
    final place = list == null
        ? context.dependOnInheritedWidgetOfExactType<CloudySlot>(
            aspect: CloudySlot.draws,
          )
        : null;
    final slot = place?.tone == null ? null : place;
    if (!_pressable && slot != null && this.tone == null) {
      final control = switch (child) {
        SizedBox(width: double.infinity, height: null, child: final box) => box,
        _ => child,
      };
      if (control is CloudyOwnRow && control.isRow) {
        return _RowContent(row: this, child: child);
      }
    }
    final ground = CloudyGround.maybeOf(context);
    final tone = this.tone ?? slot?.tone;
    final nested = slot?.nested ?? ground?.nested ?? false;
    final fills = tone == null
        ? null
        : CloudyToneFills.of(tone, p, nested: nested);
    final inside = slot == null
        ? (tone == null ? nested : ground != null)
        : slot.nested || slot.inTray;
    final round = groundInset != null && fills == null
        ? cloudyLooseCorners(context)
        : inside || groundInset != null
        ? CloudyRadii.allNested
        : CloudyRadii.allBlock;
    final corners = BorderRadius.vertical(
      top: place?.first ?? true ? round.topLeft : Radius.zero,
      bottom: place?.last ?? true ? round.bottomLeft : Radius.zero,
    );
    final content = CloudySlot.none(
      child: CloudyGround(
        tone: tone ?? ground?.tone,
        nested: nested,
        inGroove: tone == null && (ground?.inGroove ?? false),
        child: list != null
            ? DefaultTextStyle.merge(
                style: CloudyType.row.copyWith(
                  color: onPressed == null && !cloudyOpens(menu, panel) && !busy
                      ? p.textDisabled
                      : p.text,
                ),
                child: CloudyPanelRoom(
                  list: list,
                  listed: row!,
                  minHeight: minHeight,
                  padding: padding == _padding ? null : padding,
                  child: child,
                ),
              )
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  // A pick beside other controls hugs its label unless
                  // stretched.
                  widthFactor: child is CloudyPickLine && slot == null
                      ? 1
                      : null,
                  heightFactor: 1,
                  child: _Held(
                    child: Padding(
                      padding: padding,
                      child: listed == null || padding != _padding
                          ? child
                          : CloudyPanelRows.beside(
                              context,
                              leads: listed!.leads,
                              child: child,
                            ),
                    ),
                  ),
                ),
              ),
      ),
    );
    if (!_pressable) {
      return _Sinking(
        crosses: true,
        ground: _Ground(
          fills?.rest ?? const Color(0x00000000),
          const Color(0x00000000),
          corners,
          EdgeInsets.zero,
        ),
        loose: corners,
        palette: p,
        child: content,
      );
    }
    return CloudyPressable._row(
      onPressed: onPressed,
      menu: menu,
      panel: panel,
      semanticLabel: semanticLabel,
      id: id,
      fill: fills?.rest,
      pressedFill: fills?.up,
      corners: corners,
      pressedCorners: fills == null ? corners : round,
      drawsIn: drawsIn && row == null,
      semanticValue: semanticValue,
      busy: busy,
      link: link,
      toggled: toggled,
      checked: checked,
      mixed: mixed,
      selected: selected,
      expanded: expanded,
      inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
      button: button,
      role: role,
      cursor: cursor,
      groundInset: row != null
          ? CloudyPanelRow.insetOf(noted: row.noted ?? false)
          : groundInset ?? EdgeInsets.zero,
      focusNode: focusNode,
      autofocus: autofocus,
      listed: row,
      picked: this.tone == CloudyTone.chosen,
      child: content,
    );
  }
}

/// What a row holds.
class _Held extends SingleChildRenderObjectWidget {
  const _Held({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeld();
}

class _RenderHeld extends RenderProxyBox with CloudyLaysDrawings {
  @override
  void performLayout() {
    super.performLayout();
    if (fillRow(child!, constraints)) size = child!.size;
  }
}

/// The corners of the ground a row without one shows under a finger at
/// [context], [CloudySpace.loose] inside the block it lies in. Internal.
BorderRadius cloudyLooseCorners(BuildContext context) =>
    CloudyGround.maybeOf(context)?.nested ?? false
    ? CloudyRadii.allCell
    : CloudyRadii.allLoose;

/// A labelled pick may also stand beside other controls. Internal.
class CloudyPickLine extends Row {
  /// Hugs the label unless given the whole row.
  const CloudyPickLine({required super.children, super.key})
    : super(mainAxisSize: MainAxisSize.min, spacing: CloudySpace.inset);
}

/// A row with other children beside the part that lights up. Internal.
abstract interface class CloudyRowHost {
  /// The full-width part of the row.
  RenderBox get row;
}

/// A control that is a whole row of a block by itself: all a [CloudyBlockRow]
/// holds, it takes the row's place and is pressed all over. Internal.
abstract interface class CloudyOwnRow implements Widget {
  /// Whether it is one as it is built now.
  bool get isRow;

  /// The padding of a row without an explicit wrapper.
  static const EdgeInsets padding = CloudyBlockRow._padding;

  /// The row whose place this control takes, if any.
  static CloudyBlockRow? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RowContent>()?.row;
}

class _RowContent extends InheritedWidget {
  const _RowContent({required this.row, required super.child});

  final CloudyBlockRow row;

  @override
  bool updateShouldNotify(_RowContent oldWidget) => row != oldWidget.row;
}

/// The ground of a part: its fill at rest and under a finger, its corners, and
/// how far inside the part's box it lies.
@immutable
class _Ground {
  const _Ground(this.fill, this.up, this.corners, this.inset);

  final Color fill;
  final Color up;
  final BorderRadius corners;
  final EdgeInsets inset;

  /// The ground [t] of the way to [to].
  _Ground toward(_Ground to, double t, Map<int, CloudyChannels> declared) =>
      _Ground(
        cloudyOklabLerp(fill, to.fill, t, declared),
        cloudyOklabLerp(up, to.up, t, declared),
        BorderRadius.lerp(corners, to.corners, t)!,
        EdgeInsets.lerp(inset, to.inset, t)!,
      );

  @override
  bool operator ==(Object other) =>
      other is _Ground &&
      other.fill == fill &&
      other.up == up &&
      other.corners == corners &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(fill, up, corners, inset);
}

/// What moves in a part's look, told to the look alone, which only repaints:
/// how far down it is, how much under a mouse, and how far over into the
/// ground it has now. Each is made when it first moves, so a part at rest
/// holds no clock.
class _Moves extends ChangeNotifier {
  CloudyGlide? _down;
  CloudyGlide? _hover;
  CloudyGlide? _over;

  double get down => _down?.value ?? 0;
  double get hover => _hover?.value.clamp(0.0, 1.0) ?? 0;
  double get over => _over?.value.clamp(0.0, 1.0) ?? 1;

  /// The ground it comes from while [over] is under 1.
  _Ground? before;

  CloudyGlide _make(TickerProvider vsync, double value) =>
      CloudyGlide(vsync: vsync, value: value)..addListener(notifyListeners);

  CloudyGlide downOn(TickerProvider vsync) => _down ??= _make(vsync, 0);
  CloudyGlide hoverOn(TickerProvider vsync) => _hover ??= _make(vsync, 0);
  CloudyGlide overOn(TickerProvider vsync) => _over ??= _make(vsync, 1);

  /// The ground as drawn now, on its way to [ground].
  _Ground on(_Ground ground, Map<int, CloudyChannels> declared) {
    final before = this.before;
    final way = over;
    return before == null || way == 1
        ? ground
        : before.toward(ground, way, declared);
  }

  @override
  void dispose() {
    _down?.dispose();
    _hover?.dispose();
    _over?.dispose();
    super.dispose();
  }
}

/// Runs a part's moves and hands them to its look.
class _Sinking extends StatefulWidget {
  const _Sinking({
    required this.crosses,
    required this.ground,
    required this.loose,
    required this.palette,
    required this.child,
    this.lookKey,
    this.opener,
    this.pressed = false,
    this.hovered = false,
    this.drawsIn = true,
    this.veil,
  });

  final Key? lookKey;
  final CloudyOpener? opener;
  final bool pressed;
  final bool hovered;
  final bool drawsIn;

  /// Whether another ground is gone over into. Off for a fill the app hands
  /// in, which may be on its way already.
  final bool crosses;
  final _Ground ground;
  final BorderRadius loose;

  /// What a press lays over a child that hides the ground; null lays nothing.
  final Color? veil;
  final CloudyPalette palette;
  final Widget child;

  @override
  State<_Sinking> createState() => _SinkingState();
}

class _SinkingState extends State<_Sinking> with TickerProviderStateMixin {
  final _Moves _moves = _Moves();

  // One frame of a 60 Hz screen: the finger's spring is entered this far in,
  // so the frame the finger lands on already shows it going down.
  static const double _lead = 1 / 60;

  @override
  void initState() {
    super.initState();
    if (widget.hovered) _moves.hoverOn(this).hold(1);
  }

  @override
  void didUpdateWidget(_Sinking oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another theme crosses over by itself.
    if (widget.crosses &&
        oldWidget.ground != widget.ground &&
        oldWidget.palette == widget.palette) {
      _moves.before = _moves.on(oldWidget.ground, widget.palette.declared);
      _moves.overOn(this)
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    if (oldWidget.pressed != widget.pressed) {
      final down = _moves.downOn(this);
      if (widget.pressed) {
        final ahead = SpringSimulation(
          CloudyMotion.fingerDown,
          down.value,
          1,
          down.speed,
        );
        // The tone keeps its run under reduced motion; the look stands still.
        down
          ..hold(ahead.x(_lead))
          ..go(
            context,
            1,
            speed: ahead.dx(_lead),
            spring: CloudyMotion.fingerDown,
            moves: false,
          );
      } else {
        down.go(context, 0, spring: CloudyMotion.fingerUp, moves: false);
      }
    }
    if (oldWidget.hovered != widget.hovered) {
      _moves.hoverOn(this).go(context, widget.hovered ? 1 : 0, moves: false);
    }
  }

  @override
  void dispose() {
    _moves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Look(
    key: widget.lookKey,
    opener: widget.opener,
    moves: _moves,
    still: !widget.drawsIn || cloudyReduceMotion(context),
    ground: widget.ground,
    loose: widget.loose,
    veil: widget.veil,
    declared: widget.palette.declared,
    child: widget.child,
  );
}

class _Look extends SingleChildRenderObjectWidget {
  const _Look({
    required this.opener,
    required this.moves,
    required this.still,
    required this.ground,
    required this.loose,
    required this.veil,
    required this.declared,
    required super.child,
    super.key,
  });

  final CloudyOpener? opener;
  final _Moves moves;
  final bool still;
  final _Ground ground;
  final BorderRadius loose;
  final Color? veil;
  final Map<int, CloudyChannels> declared;

  @override
  _RenderLook createRenderObject(BuildContext context) =>
      _RenderLook(opener, moves)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLook renderObject) =>
      renderObject.take(this);
}

class _RenderLook extends RenderProxyBox {
  _RenderLook(this._opener, this._moves);

  final CloudyOpener? _opener;
  final _Moves _moves;
  bool _still = false;
  _Ground _ground = const _Ground(
    Color(0x00000000),
    Color(0x00000000),
    BorderRadius.zero,
    EdgeInsets.zero,
  );
  BorderRadius _loose = BorderRadius.zero;
  Color? _veil;
  Map<int, CloudyChannels> _declared = const {};

  void take(_Look look) {
    if (_still == look.still &&
        _ground == look.ground &&
        _loose == look.loose &&
        _veil == look.veil &&
        identical(_declared, look.declared)) {
      return;
    }
    _still = look.still;
    _ground = look.ground;
    _loose = look.loose;
    _veil = look.veil;
    _declared = look.declared;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _moves.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _moves.removeListener(markNeedsPaint);
    super.detach();
  }

  // A ground lower than 40px gives less, or it would read as shrinking.
  static const double _smallShare = 0.05;

  // How much of its tone a mouse gives it.
  static const double _faint = 0.6;

  // A mouse and a finger move it alike.
  double get _given => math.max(_moves.down, _moves.hover);

  /// The ground's box as drawn now: one that is there at rest draws in under a
  /// finger; one that only shows then has its place from the start.
  Rect get look {
    if (_lent case final row?) return row.inset.deflateRect(Offset.zero & size);
    final ground = _moves.on(_ground, _declared);
    final box = ground.inset.deflateRect(Offset.zero & size);
    if (_still || ground.fill.a == 0 || _veil != null) return box;
    final side = math.min(CloudyMotion.sink, box.shortestSide * _smallShare);
    return box.deflate(side * _given);
  }

  double get _toned =>
      math.max(_moves.down, _moves.hover * _faint).clamp(0.0, 1.0);

  RenderCloudyPanelRow? get _lent => switch (_opener) {
    final _CloudyPressableState part when part.widget.listed != null =>
      part._lent,
    _ => null,
  };

  /// The fill as drawn now.
  Color get fillNow {
    if (_lent != null) return const Color(0x00000000);
    final ground = _moves.on(_ground, _declared);
    return cloudyOklabLerp(ground.fill, ground.up, _toned, _declared);
  }

  /// The corners as drawn now.
  BorderRadius get cornersNow {
    if (_lent != null) return CloudyRadii.allNested;
    final round = _still
        ? _ground.corners
        : BorderRadius.lerp(
            _moves.on(_ground, _declared).corners,
            _loose,
            _given.clamp(0.0, 1.0),
          )!;
    if (!_bareRow) return round;
    // An app's Column or ListView has no slots. Only rows sharing a whole
    // edge join. Walk through wrappers that leave the row its full size.
    RenderBox row = this;
    while (row.parent is RenderBox) {
      final box = row.parent! as RenderBox;
      if (box is RenderFlex) break;
      if (!box.hasSize || box.size != size || _insideRow(box) != row) {
        return round;
      }
      row = box;
    }
    final (before, after, reverse) = switch (row.parent) {
      final RenderFlex column when column.direction == Axis.vertical => (
        column.childBefore(row),
        column.childAfter(row),
        column.verticalDirection == VerticalDirection.up,
      ),
      final RenderSliverList list when list.constraints.axis == Axis.vertical =>
        (
          list.childBefore(row),
          list.childAfter(row),
          list.constraints.axisDirection == AxisDirection.up,
        ),
      _ => (null, null, false),
    };
    if (before == null && after == null) return round;
    return BorderRadius.vertical(
      top: _joins(row, reverse ? after : before) ? Radius.zero : round.topLeft,
      bottom: _joins(row, reverse ? before : after)
          ? Radius.zero
          : round.bottomLeft,
    );
  }

  static bool _joins(RenderBox row, RenderBox? other) {
    if (other == null || !other.hasSize || other.size.width != row.size.width) {
      return false;
    }
    if (row.parentData case FlexParentData(:final offset)) {
      final there = (other.parentData! as FlexParentData).offset;
      if (offset.dx != there.dx ||
          (offset.dy + row.size.height != there.dy &&
              there.dy + other.size.height != offset.dy)) {
        return false;
      }
    }
    RenderBox? part = other;
    while (part != null && part.hasSize && part.size == other.size) {
      if (part is _RenderLook) return part._bareRow;
      part = _insideRow(part);
    }
    return false;
  }

  bool get _bareRow =>
      _ground.fill.a == 0 &&
      _ground.inset == EdgeInsets.zero &&
      _opener is _CloudyPressableState &&
      _opener.widget._ringInside;

  static RenderBox? _insideRow(RenderBox box) => switch (box) {
    CloudyRowHost(:final row) => row,
    RenderObjectWithChildMixin<RenderBox>(:final child) => child,
    _ => null,
  };

  // What draws its content now, and how much of it is left here.
  CloudyCover? get _cover => switch (_opener) {
    null => null,
    final opener => CloudyOpener.coverOf(opener),
  };

  double get _left => _cover?.leaves(_opener!) ?? 1;

  // While a page that grew out of it stands open, the page is this part.
  bool get _away => _cover?.takesGround ?? false;

  @override
  bool paintsChild(RenderBox child) => _left > 0;

  // A ground answers a finger wherever it is drawn.
  @override
  bool hitTestSelf(Offset position) =>
      _ground.fill.a > 0 &&
      _ground.corners.toRRect(Offset.zero & size).contains(position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_away) {
      _leftLayer.layer = null;
      return;
    }
    void lay(Color fill) {
      if (fill.a == 0) return;
      context.canvas.drawRRect(
        cornersNow.toRRect(look.shift(offset)),
        Paint()..color = fill,
      );
    }

    lay(fillNow);
    _paintLeft(context, offset);
    if (_veil case final veil?) lay(veil.withValues(alpha: veil.a * _toned));
  }

  void _paintLeft(PaintingContext context, Offset offset) {
    final left = _left;
    if (left == 1) {
      _leftLayer.layer = null;
      super.paint(context, offset);
    } else if (left > 0) {
      _leftLayer.layer = context.pushOpacity(
        offset,
        (left * 255).round(),
        super.paint,
        oldLayer: _leftLayer.layer,
      );
    } else {
      _leftLayer.layer = null;
    }
  }

  final LayerHandle<OpacityLayer> _leftLayer = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _leftLayer.layer = null;
    super.dispose();
  }

  // Whatever changes in the row while a page draws it asks the page to paint.
  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    if (_opener case final opener? when attached) {
      CloudyOpener.contentChanged(opener);
    }
  }

  /// Draws the content where a page has it.
  void paintContent(PaintingContext context, Offset offset) =>
      super.paint(context, offset);
}
