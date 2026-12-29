// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabBar: the tabs at the foot of an app. Each is its drawing beside its
// word, the open one on a tile, the light. It slides to the tab that opens or
// lies under a finger that slides over the bar, and a tab takes its colour,
// drawing and word as one, by as much of it as lies there (tab_light.dart): a
// slide paints and does nothing else.
//
// In a `CloudyFoot` the bar lies on the foot's block; anywhere else it is a
// block of its own. Where a word does not fit beside its drawing it goes under
// it, on every tab at once.
//
// On iOS with Liquid Glass (26+) the bar is Apple's own UITabBar instead
// (native_bar.dart): Apple's glass, lens and adaptive item colours, the sprite
// glyphs, Onest and the selection in sapphire, over a page-colour fade.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/control_paint.dart' show CloudyFollow;
import 'package:cloudy_xui/src/foot.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tab_light.dart';
import 'package:cloudy_xui/src/tab_pages.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thumb_row.dart' show CloudyPickFeedback;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart'
    show precisionErrorTolerance, visibleForTesting;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The space between the bar's block and the OS bottom inset.
const double cloudyTabBarGap = CloudySpace.edge;

/// Apple's UITabBar extent before the native bar reports its own, the OS
/// inset not included: 49, as the iOS 27 simulator reported it (83 over a
/// 34pt home indicator).
const double cloudyNativeTabBarHeight = 49;

const double _pad = CloudySpace.nested;
// How far inside its tab the light lies.
const double _apart = CloudySpace.loose / 2;
const double _glyph = CloudyControls.glyph;
// What a drawing leaves free over it in its box: a word under it has as much
// under its letters.
const double _air = _glyph / 8;
// The number is a pill, and the drawing stands in the middle of its place.
const double _place = CloudyControls.pill;
const double _between = CloudySpace.joined;
const double _under = 2;
const double _side = 6;
const TextStyle _word = CloudyType.group;

/// How the tabs stand in a width: their word beside the drawing or under it,
/// at a scale it fits in, and how high the tile is.
typedef _Fit = ({bool beside, TextScaler scaler, double tile});

double _lineOf(TextScaler scaler) =>
    (scaler.scale(_word.fontSize!) * _word.height! - precisionErrorTolerance)
        .ceilToDouble();

_Fit _fit(BuildContext context, List<CloudyTabBarItem> items, double width) {
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final place = (width - 2 * _pad) / items.length - 2 * _side;
  double widest(TextScaler scaler) {
    var most = 0.0;
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: _word),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      most = math.max(most, painter.width.ceilToDouble());
      painter.dispose();
    }
    return most;
  }

  final words = widest(scaler);
  if (words + _place + _between <= place) {
    return (
      beside: true,
      scaler: scaler,
      tile: math.max(CloudyControls.button, _lineOf(scaler) + 2 * _side),
    );
  }
  // Under its drawing a word has the whole place. One that is still too wide
  // grows only as far as it fits, and never under its own size.
  final size = _word.fontSize!;
  final fits = words <= place
      ? scaler
      : TextScaler.linear(
          math.max(1, scaler.scale(size) / size * place / words),
        );
  return (
    beside: false,
    scaler: fits,
    tile: math.max(
      CloudyControls.hit,
      _glyph + _under + _lineOf(fits) + 2 * _side,
    ),
  );
}

/// How wide the bar's block is in a window: a phone's width, or the column.
double _blockWidth(BuildContext context) {
  final media = MediaQuery.of(context);
  final room =
      media.size.width - media.padding.horizontal - 2 * CloudySpace.edge;
  return room.clamp(0.0, CloudyLayout.column - 2 * CloudySpace.edge);
}

/// The package-drawn [bar]'s own height in a scaffold; the gap and the OS
/// inset below it are not included.
double cloudyTabBarHeight(BuildContext context, CloudyTabBar bar) =>
    _fit(context, bar.items, _blockWidth(context)).tile + 2 * _pad;

/// One item of a [CloudyTabBar].
@immutable
class CloudyTabBarItem {
  /// Constructs a [CloudyTabBarItem].
  const CloudyTabBarItem({required this.icon, required this.label, this.badge});

  /// The item's glyph.
  final CloudyIcons icon;

  /// The item's name, sentence case.
  final String label;

  /// How much waits in a tab that is not open, a short number: it has the
  /// place of the [icon] while the light is not on the tab, and another number
  /// comes where the old one stood. A screen reader hears it after the name
  /// either way. Null draws none.
  final String? badge;

  @override
  bool operator ==(Object other) =>
      other is CloudyTabBarItem &&
      other.icon == icon &&
      other.label == label &&
      other.badge == badge;

  @override
  int get hashCode => Object.hash(icon, label, badge);
}

/// The tabs of an app, one of them open.
///
/// As the last child of a `CloudyFoot` it shares the foot's block and leaves
/// for the keyboard; alone as the foot of a `CloudyScreen` it is a block of its
/// own and the keyboard comes over it; in `CloudyScaffold(tabBar:)` it floats
/// over the page, which gets its height as padding.
///
/// The `CloudyTabPages` in the same `CloudyScreen` slide with it. A finger that
/// slides over it takes the light and the pages along and opens the tab it lets
/// go of. One that goes away from the bar opens none.
///
/// ```dart
/// CloudyTabBar(
///   items: const [
///     CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
///     CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
///   ],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
/// )
/// ```
class CloudyTabBar extends StatefulWidget {
  /// Constructs a [CloudyTabBar].
  const CloudyTabBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
    super.key,
    this.pages,
  }) : assert(items.length > 0, 'CloudyTabBar: items is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < items.length,
         'CloudyTabBar: selectedIndex is outside the items',
       );

  /// The index of the open tab.
  final int selectedIndex;

  /// Invoked with an item's index on a tap, Enter, or Space; the open tab's
  /// own too, which an app answers by going to the start of its page. A finger
  /// that slides over the bar invokes it as it lets go of another tab.
  final ValueChanged<int> onSelected;

  /// The items, start to end.
  final List<CloudyTabBarItem> items;

  /// The controller of the `CloudyTabPages` that go along with the bar, where
  /// the two are not in one `CloudyScreen`: in one they find each other.
  final CloudyTabPagesController? pages;

  @override
  State<CloudyTabBar> createState() => _CloudyTabBarState();
}

class _CloudyTabBarState extends State<CloudyTabBar>
    with TickerProviderStateMixin
    implements CloudyPagesBar {
  late final CloudyGlassSupport _support;

  late CloudyTabLight _light = _lightOf(widget);

  // Those of the sets of tabs before this one, which may still be leaving.
  final List<CloudyTabLight> _lightsBefore = [];
  late final CloudyGlide _down = CloudyGlide(vsync: this);

  CloudyTabLight _lightOf(CloudyTabBar bar) =>
      CloudyTabLight(this, count: bar.items.length, open: bar.selectedIndex);

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
    CloudyFootPlace.takeTabs(context);
    widget.pages?.attachBar(this);
  }

  CloudyTabsPlace? _place;

  // The pages it found by itself, for as long as a finger slides and what
  // follows from that: another set, or one on another tab, is not its own.
  CloudyTabPagesController? _found;

  @override
  bool get isGiven => widget.pages?.hasPages ?? false;

  CloudyTabPagesController? get _along => isGiven ? widget.pages : _found;

  void _findPages() {
    final found = _place?.pagesOf(this);
    _found = found?.stand == (widget.items.length, widget.selectedIndex)
        ? found
        : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final place = CloudyTabsScope.of(context);
    if (_place == place) return;
    _place?.leave(this);
    _place = place?..join(this);
  }

  @override
  void deactivate() {
    _place?.leave(this);
    _place = _found = null;
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CloudyTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pages != widget.pages) {
      oldWidget.pages?.detachBar(this);
      widget.pages?.attachBar(this);
      _place?.join(this);
      _light.go(context, widget.selectedIndex);
    }
    final to = widget.selectedIndex;
    if (oldWidget.items.length != widget.items.length) {
      // Another set of tabs: one gives way to the other, each with its light.
      _lightsBefore.add(_light);
      _light = _lightOf(widget);
      _slides = false;
    } else if (cloudyNativeApple()) {
      _light.put(to);
    } else if (_light.open != to && (!_slides || _away)) {
      _light.go(context, to);
    }
  }

  @override
  void dispose() {
    widget.pages?.detachBar(this);
    _support.removeListener(_onSupport);
    for (final light in _lightsBefore) {
      light.dispose();
    }
    _lightsBefore.clear();
    _light.dispose();
    _down.dispose();
    _gap.dispose();
    super.dispose();
  }

  // The row of an earlier set of tabs is gone: its light goes with it.
  void _lightGone(CloudyTabLight light) {
    if (identical(light, _light)) return;
    if (!_lightsBefore.remove(light)) return;
    light.dispose();
  }

  void _onSupport() {
    // Apple's bar draws no light: one still on its way has nowhere to be.
    if (cloudyNativeApple()) _light.put(widget.selectedIndex);
    setState(() {});
  }

  @override
  bool accepts(int count, int open) =>
      !_slides && widget.items.length == count && widget.selectedIndex == open;

  @override
  void follow(double at) => _light.follow(at);

  @override
  void land(int to, double speed) {
    _light.go(context, to, speed: speed);
    if (to != widget.selectedIndex) widget.onSelected(to);
  }

  // A new item ticks; the selected one pressed again does not.
  void _select(int i) {
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected(i);
  }

  void _sink({required bool down}) => _down.go(
    context,
    down ? 1 : 0,
    spring: down ? CloudyMotion.fingerDown : CloudyMotion.fingerUp,
    moves: false,
  );

  // The open tab lies on the light, so the light answers for its press.
  void _press(int i, {required bool down}) {
    if (!mounted || (down && i != widget.selectedIndex)) return;
    _sink(down: down);
  }

  void _cancelSlide() {
    if (!_slides) return;
    _slides = false;
    _sink(down: false);
    if (!_away) _land(widget.selectedIndex, 0);
  }

  // A finger that slides over the bar. The light closes the gap to it on a
  // spring of its own and lies under it from then on.
  bool _slides = false;
  bool _away = false;
  double _finger = 0;
  int _near = 0;
  late final CloudyGlide _gap = CloudyGlide(vsync: this)..addListener(_follow);

  // How far beside the bar a finger may go before it wants no tab any more.
  static const double _off = 56;

  double _tabAt(Offset at, Size size) {
    final count = widget.items.length;
    final along = at.dx / size.width * count - 0.5;
    return (Directionality.of(context) == TextDirection.rtl
            ? count - 1 - along
            : along)
        .clamp(0.0, count - 1.0);
  }

  void _take(double finger) {
    _finger = finger;
    _gap
      ..hold(_light.at - finger)
      ..go(context, 0, spring: CloudyMotion.fingerDown);
  }

  void _slideStart(Offset at, Size size) {
    _findPages();
    _slides = true;
    _away = false;
    _near = _light.at.round();
    _sink(down: true);
    _take(_tabAt(at, size));
  }

  void _slide(Offset at, Size size) {
    if (!_slides) return;
    final away = at.dy < -_off || at.dy > size.height + _off;
    final finger = _tabAt(at, size);
    if (away != _away) {
      _away = away;
      _sink(down: !away);
      if (away) return _land(widget.selectedIndex, 0);
      return _take(finger);
    }
    if (away) return;
    _finger = finger;
    _follow();
  }

  void _follow() {
    if (!_slides || _away) return;
    final at = _finger + _gap.value;
    _light.follow(at);
    _along?.follow(at);
    final near = _finger.round();
    if (near == _near) return;
    _near = near;
    cloudySelectionTick(context);
  }

  // Let go in a hurry it goes on to the tab it is on its way to.
  void _slideEnd(double speed) {
    if (!_slides) return;
    _slides = false;
    if (_away) return;
    _sink(down: false);
    final last = widget.items.length - 1;
    final to = (_finger + speed * 0.08).round().clamp(0, last);
    _land(to, speed);
    if (to == widget.selectedIndex) return;
    widget.onSelected(to);
    // An app that keeps its selection has the light back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _slides || _light.open == widget.selectedIndex) return;
      _land(widget.selectedIndex, 0);
    });
  }

  void _land(int to, double speed) {
    _light.go(context, to, speed: speed);
    _along?.land(to, speed);
  }

  @override
  Widget build(BuildContext context) {
    // The bar is one control to a menu anchor around it, drawn or Apple's;
    // Apple's platform view node carries no action and no role.
    if (cloudyNativeApple()) {
      return CloudyControlFamily(
        unseen: true,
        child: _NativeTabBar(bar: widget),
      );
    }
    final p = CloudyTokens.of(context).palette;
    if (CloudyGround.maybeOf(context) != null) {
      return LayoutBuilder(
        builder: (context, constraints) =>
            _tabs(context, _fit(context, widget.items, constraints.maxWidth)),
      );
    }
    final media = MediaQuery.of(context);
    final inset = media.padding.bottom;
    final width = _blockWidth(context);
    final fit = _fit(context, widget.items, width);
    return Stack(
      children: [
        Positioned.fill(
          child: _fade(
            p.bg,
            inset: inset,
            extent: inset + cloudyTabBarGap + fit.tile + 2 * _pad,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            left: media.padding.left,
            right: media.padding.right,
            bottom: inset + cloudyTabBarGap,
          ),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface1,
                  borderRadius: CloudyRadii.allBlock,
                ),
                child: CloudyGround(
                  tone: CloudyTone.plain,
                  child: Builder(builder: (context) => _tabs(context, fit)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // A tab as last handed to the tree, for what it was made of: another one that
  // opens builds none of it.
  final Map<int, (Object, Widget)> _made = {};

  Widget _tab(int i, CloudyTabBarItem item, _Fit fit, CloudyPalette p) {
    final open = i == widget.selectedIndex;
    final of = (item, fit, open, _light, p);
    if (_made[i] case (final had, final made) when had == of) return made;
    final made = Expanded(
      child: Listener(
        onPointerDown: (_) => _press(i, down: true),
        onPointerUp: (_) => _press(i, down: false),
        onPointerCancel: (_) {
          if (!mounted) return;
          if (_slides) return _cancelSlide();
          _press(i, down: false);
        },
        child: CloudyPressable(
          key: ValueKey('cloudyTabBarItem$i'),
          onPressed: () => _select(i),
          button: false,
          selected: open,
          pressedFill: const Color(0x00000000),
          groundInset: const EdgeInsets.symmetric(horizontal: _apart),
          semanticLabel: item.badge == null
              ? item.label
              : '${item.label} ${item.badge}',
          child: _Item(item, fit, light: _light, index: i, open: open),
        ),
      ),
    );
    _made[i] = (of, made);
    return made;
  }

  Widget _tabs(BuildContext context, _Fit fit) {
    final p = CloudyTokens.of(context).palette;
    final items = widget.items;
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _pad - _apart,
          vertical: _pad,
        ),
        child: CloudySwap(
          state: items.length,
          inTurn: true,
          child: _LightSet(
            light: _light,
            gone: _lightGone,
            child: Builder(
              builder: (context) {
                Size size() => (context.findRenderObject()! as RenderBox).size;
                return GestureDetector(
                  excludeFromSemantics: true,
                  onHorizontalDragStart: (drag) =>
                      _slideStart(drag.localPosition, size()),
                  onHorizontalDragUpdate: (drag) =>
                      _slide(drag.localPosition, size()),
                  onHorizontalDragEnd: (drag) {
                    final ltr = Directionality.of(context) == TextDirection.ltr;
                    final along =
                        (drag.primaryVelocity ?? 0) /
                        size().width *
                        items.length;
                    _slideEnd(ltr ? along : -along);
                  },
                  onHorizontalDragCancel: _cancelSlide,
                  child: _TileRow(
                    key: const ValueKey('cloudyTabBarTiles'),
                    light: _light,
                    down: _down,
                    still: cloudyReduceMotion(context),
                    mirrored: Directionality.of(context) == TextDirection.rtl,
                    fill: p.surface2,
                    pressed: p.surface3,
                    child: CloudyControlFamily(
                      child: CloudyReadingOrder(
                        child: Row(
                          children: [
                            for (final (i, item) in items.indexed)
                              _tab(i, item, fit, p),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The fade under the bar: the page colour, solid through the OS inset (the
/// home indicator), clear at the bar's top edge.
Widget _fade(Color bg, {required double inset, required double extent}) =>
    CloudyBarFade(
      key: const ValueKey('cloudyTabBarFade'),
      color: bg,
      inset: inset,
      extent: extent,
      bottom: true,
    );

/// One tab's drawing, or the number that has its place, and its word.
class _Item extends StatefulWidget {
  const _Item(
    this.item,
    this.fit, {
    required this.light,
    required this.index,
    required this.open,
  });

  final CloudyTabBarItem item;
  final _Fit fit;
  final CloudyTabLight light;
  final int index;
  final bool open;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> with SingleTickerProviderStateMixin {
  // How much of a number there is, wherever the light lies.
  late final CloudyGlide _waits = CloudyGlide(
    vsync: this,
    value: widget.item.badge == null ? 0 : 1,
  );

  // It leaves as the number it was.
  String? _number;

  @override
  void didUpdateWidget(_Item oldWidget) {
    super.didUpdateWidget(oldWidget);
    final to = widget.item.badge == null ? 0.0 : 1.0;
    if (_waits.goal != to) _waits.go(context, to, moves: false);
  }

  @override
  void dispose() {
    _waits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyPickFeedback(
    builder: (context, touch) => CloudyFollow(
      to: touch.down || touch.over ? 1 : 0,
      moves: false,
      spring: touch.down ? CloudyMotion.fingerDown : CloudyMotion.travel,
      builder: _contents,
    ),
  );

  Widget _contents(BuildContext context, CloudyGlide held) {
    final _Item(:item, :fit, :light, :index, :open) = widget;
    final p = CloudyTokens.of(context).palette;
    final (rest, lit) = (p.text4, CloudyMix.accentLabel(p));
    final built = open ? lit : rest;
    Widget inked(Widget child) => CloudyTabInk(
      light: light,
      index: index,
      rest: rest,
      held: held,
      bright: p.text,
      lit: lit,
      asLit: open,
      declared: p.declared,
      child: child,
    );
    final label = Text(
      item.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textScaler: fit.scaler,
      style: _word.copyWith(color: built),
    );
    final word = CloudyLetters(
      style: _word,
      scaler: fit.scaler,
      under: !fit.beside,
      child: inked(label),
    );
    _number = item.badge ?? _number;
    final drawing = CloudyTabPlace(
      light: light,
      index: index,
      waits: _waits,
      height: fit.beside ? _place : _glyph,
      beside: fit.beside ? Directionality.of(context) : null,
      still: cloudyReduceMotion(context),
      drawing: inked(
        IconTheme(
          data: IconThemeData(color: built, size: _glyph),
          child: CloudyIcon(item.icon),
        ),
      ),
      badge: switch (_number) {
        // As large as its place: the name beside it grows.
        final number? => MediaQuery.withNoTextScaling(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: _place),
            child: CloudyTag(number, variant: CloudyTagVariant.warning),
          ),
        ),
        null => null,
      },
    );
    return SizedBox(
      height: fit.tile,
      child: Padding(
        padding: EdgeInsets.fromLTRB(_side, 0, _side, fit.beside ? 0 : _air),
        child: fit.beside
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: _between,
                children: [
                  drawing,
                  Flexible(child: word),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: _under,
                children: [drawing, word],
              ),
      ),
    );
  }
}

/// Tells [gone] which light went with this row of tabs when it leaves.
class _LightSet extends StatefulWidget {
  const _LightSet({
    required this.light,
    required this.gone,
    required this.child,
  });

  final CloudyTabLight light;
  final ValueChanged<CloudyTabLight> gone;

  /// The row of tabs.
  final Widget child;

  @override
  State<_LightSet> createState() => _LightSetState();
}

class _LightSetState extends State<_LightSet> {
  @override
  void didUpdateWidget(_LightSet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A row of tabs come back for the same count takes this light instead.
    if (!identical(oldWidget.light, widget.light)) {
      final gone = widget.gone;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        gone(oldWidget.light);
      });
    }
  }

  @override
  void dispose() {
    widget.gone(widget.light);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Where the tile of the bar whose tabs [box] draws is now. Internal.
@visibleForTesting
Rect debugCloudyTabTile(RenderObject box) => (box as _RenderTileRow).tile;

/// The tabs on their light.
class _TileRow extends SingleChildRenderObjectWidget {
  const _TileRow({
    required this.light,
    required this.down,
    required this.still,
    required this.mirrored,
    required this.fill,
    required this.pressed,
    required super.child,
    super.key,
  });

  final CloudyTabLight light;
  final CloudyGlide down;
  final bool still;
  final bool mirrored;
  final Color fill;
  final Color pressed;

  @override
  _RenderTileRow createRenderObject(BuildContext context) =>
      _RenderTileRow(light, down)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTileRow renderObject) =>
      renderObject.take(this);
}

class _RenderTileRow extends RenderProxyBox {
  _RenderTileRow(this._light, this._down);

  CloudyTabLight _light;
  final CloudyGlide _down;
  bool _still = false;
  bool _mirrored = false;
  Color _fill = const Color(0x00000000);
  Color _pressed = const Color(0x00000000);

  void take(_TileRow row) {
    if (!identical(row.light, _light)) {
      if (attached) {
        _light.removeListener(markNeedsPaint);
        row.light.addListener(markNeedsPaint);
      }
      _light = row.light;
    }
    _still = row.still;
    _mirrored = row.mirrored;
    _fill = row.fill;
    _pressed = row.pressed;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _light.addListener(markNeedsPaint);
    _down.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _light.removeListener(markNeedsPaint);
    _down.removeListener(markNeedsPaint);
    super.detach();
  }

  Rect _boxAt(double at) {
    final width = size.width / _light.count;
    final from = _mirrored ? _light.count - 1 - at : at;
    final box = Rect.fromLTWH(
      from * width + _apart,
      0,
      width - 2 * _apart,
      size.height,
    );
    return _still ? box : box.deflate(CloudyMotion.sink * _down.value);
  }

  /// The tile as drawn now.
  Rect get tile => _boxAt(_light.at);

  @override
  void paint(PaintingContext context, Offset offset) {
    final fill = Color.lerp(_fill, _pressed, _down.value.clamp(0.0, 1.0))!;
    void lay(Rect box, double share) => context.canvas.drawRRect(
      CloudyRadii.allNested.toRRect(box.shift(offset)),
      Paint()..color = fill.withValues(alpha: fill.a * share),
    );
    if (_light.steps) {
      for (var i = 0; i < _light.count; i++) {
        if (_light.on(i) > 0) lay(_boxAt(i.toDouble()), _light.on(i));
      }
    } else {
      lay(tile, 1);
    }
    super.paint(context, offset);
  }
}

// MARK: Apple's bar

class _NativeTabBar extends StatefulWidget {
  /// Constructs the native tab bar.
  const _NativeTabBar({required this.bar});

  final CloudyTabBar bar;

  @override
  State<_NativeTabBar> createState() => _NativeTabBarState();
}

class _NativeTabBarState extends State<_NativeTabBar> {
  double? _extent;
  bool _glyphsReady = false;
  CloudyBarExtents? _extents;
  // Bumped after each native selection, so the next build pushes Dart's
  // selection back even when the app kept it.
  int _resync = 0;

  Iterable<CloudyIcons> get _icons => widget.bar.items.map((item) => item.icon);

  @override
  void initState() {
    super.initState();
    _loadGlyphs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _extents = CloudyBarExtentsScope.maybeOf(context);
  }

  @override
  void didUpdateWidget(_NativeTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_icons.every(cloudyBarGlyphSettled)) _loadGlyphs();
  }

  void _loadGlyphs() {
    _glyphsReady = _icons.every(cloudyBarGlyphSettled);
    if (_glyphsReady) return;
    // A glyph that fails to render is reported there and its item shows
    // without it.
    unawaited(
      cloudyBarGlyphs(_icons).then((_) {
        if (mounted) setState(() => _glyphsReady = true);
      }),
    );
  }

  VoidCallback? _onEvent(String method, Object? arguments) {
    switch ((method, arguments)) {
      case ('selected', {'index': final int index})
          when index >= 0 && index < widget.bar.items.length:
        setState(() => _resync++);
        // A new tab ticks; the selected one picked again does not.
        if (index != widget.bar.selectedIndex) cloudySelectionTick(context);
        return () => widget.bar.onSelected(index);
      default:
        return null;
    }
  }

  void _onExtent(double extent) {
    setState(() => _extent = extent);
    _extents?.bottom = extent;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's colours in the app's theme, not the OS appearance.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final inset = MediaQuery.paddingOf(context).bottom;
    final extent = _extent ?? inset + cloudyNativeTabBarHeight;
    final bar = widget.bar;
    return SizedBox(
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _fade(p.bg, inset: inset, extent: extent),
          if (_glyphsReady)
            CloudyNativeBar(
              name: 'tab bar',
              viewType: 'cloudy_xui/tabbar',
              payload: {
                'items': [
                  for (final item in bar.items)
                    {
                      'label': item.label,
                      'icon': cloudyBarGlyph(item.icon),
                      'badge': item.badge,
                    },
                ],
                'selected': bar.selectedIndex,
                'accent': p.accent.toARGB32(),
                'chip': p.surface2.toARGB32(),
                'chipText': p.text3.toARGB32(),
                'dark': dark,
              },
              signature: [
                for (final item in bar.items)
                  '${item.label}|${item.icon.name}|${item.badge}',
                bar.selectedIndex,
                p.accent.toARGB32(),
                p.surface2.toARGB32(),
                p.text3.toARGB32(),
                dark,
                _resync,
              ].join('\n'),
              onEvent: _onEvent,
              onExtent: _onExtent,
            ),
        ],
      ),
    );
  }
}
