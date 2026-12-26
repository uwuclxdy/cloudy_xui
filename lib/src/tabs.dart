// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabs: the parts of one page side by side as words, with a tile gliding
// under the picked one. The family reports the pick; what a tab shows is the
// app's. More tabs than fit scroll, and the tile stays in sight.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/comings.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyTakenPointer;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thumb_row.dart' show CloudyPickFeedback;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/physics.dart' show SpringSimulation, Tolerance;
import 'package:material_ui/material_ui.dart';

/// One tab: its label and an optional count beside it.
class CloudyTab {
  /// A tab named [label].
  const CloudyTab(this.label, {this.badge});

  /// The tab's word, sentence case.
  final String label;

  /// A count after the word; null draws none.
  final String? badge;
}

/// The parts of one page, one of them picked: a tile glides under it.
///
/// ```dart
/// CloudyTabs(
///   tabs: const [CloudyTab('Overview'), CloudyTab('Activity', badge: '12')],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
/// )
/// ```
///
/// Tabs move about a page. A setting that is one of a few words is a
/// `CloudySegmented`, and the parts of the whole app are a `CloudyTabBar`.
///
/// The words start [CloudySpace.inset] from its edge, as the text of a block
/// does. Tabs that do not all fit scroll, and go soft at the edge where there
/// are more. When they fit, sliding from the picked tab takes the tile along;
/// sliding from another lights the words instead. Lift to pick.
class CloudyTabs extends StatefulWidget {
  /// A row of [tabs].
  const CloudyTabs({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.autofocus = false,
  }) : assert(tabs.length > 0, 'CloudyTabs: tabs is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < tabs.length,
         'CloudyTabs: selectedIndex is outside the tabs',
       );

  /// The tabs, in reading order: from the right under right-to-left text.
  final List<CloudyTab> tabs;

  /// Which one is picked.
  final int selectedIndex;

  /// Hears the index of a tab on a tap, slide, Enter or Space.
  final ValueChanged<int> onSelected;

  /// Whether the picked tab takes focus when it appears.
  final bool autofocus;

  @override
  State<CloudyTabs> createState() => _CloudyTabsState();
}

class _CloudyTabsState extends State<CloudyTabs> with TickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();
  final Map<(String, int), GlobalKey> _spots = {};
  late List<GlobalKey> _keys = _keysForTabs();

  // A tab is told by its label, two with the same one by their number.
  List<GlobalKey> _keysForTabs() {
    final seen = <String, int>{};
    return widget.tabs.map((tab) {
      final n = seen.update(tab.label, (n) => n + 1, ifAbsent: () => 0);
      return _spots.putIfAbsent((tab.label, n), GlobalKey.new);
    }).toList();
  }

  _OnTheWay? _way;
  int? _pointer;
  bool _carries = false;
  int? _under;

  bool get _fits => _scroll.position.maxScrollExtent == 0;

  int? _at(Offset global) {
    if (!_fits) return null;
    for (var i = 0; i < widget.tabs.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject();
      if (box is RenderBox && box.size.contains(box.globalToLocal(global))) {
        return i;
      }
    }
    return null;
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return _cancel();
    if (event.pointer == cloudyTakenPointer) return;
    final start = _at(event.position);
    if (start == null) return;
    _pointer = event.pointer;
    _carries = start == widget.selectedIndex;
  }

  void _slide(Offset global) {
    if (_pointer == null) return;
    final under = _at(global);
    if (_under != under) setState(() => _under = under);
  }

  // A cancelled pointer ends an accepted drag too. Only an up can commit it.
  void _up(PointerUpEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    final pick = _under;
    _cancel();
    if (pick == null || pick == widget.selectedIndex) return;
    if (_at(event.position) == pick) _select(pick);
  }

  void _cancel() {
    _pointer = null;
    if (mounted && _under != null) setState(() => _under = null);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(at: true));
  }

  @override
  void didUpdateWidget(CloudyTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = _keysForTabs();
    final changed = oldWidget.selectedIndex != widget.selectedIndex;
    if (changed || !listEquals(_keys, keys)) {
      _pointer = _under = null;
    }
    _keys = keys;
    if (changed || oldWidget.tabs.length != widget.tabs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(at: false));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Brings the picked tab into sight with a little of the next one, so it is
  // plain that there are more.
  void _show({required bool at}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.maxScrollExtent == 0) return;
    final spot = _keys[widget.selectedIndex].currentContext;
    final row = position.context.storageContext.findRenderObject();
    if (spot == null || row is! RenderBox) return;
    final box = spot.findRenderObject()! as RenderBox;
    final left = box.localToGlobal(Offset.zero, ancestor: row).dx;
    final before = left - CloudyControls.hit;
    final after = left + box.size.width + CloudyControls.hit - row.size.width;
    final way = before < 0
        ? before
        : after > 0
        ? after
        : 0.0;
    if (way == 0) return;
    final rtl = position.axisDirection == AxisDirection.left;
    final to = (position.pixels + (rtl ? -way : way)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (at || cloudyReduceMotion(context)) {
      position.jumpTo(to);
      return;
    }
    // On the spring of the tile, so the two are one movement, and from the
    // speed it still has from the last pick.
    (position as ScrollPositionWithSingleContext).beginActivity(
      _way = _OnTheWay(
        position,
        SpringSimulation(
          CloudyMotion.travel,
          position.pixels,
          to,
          _way?.velocity ?? 0,
          snapToEnd: true,
          tolerance: const Tolerance(distance: 0.1, velocity: 2),
        ),
        position.context.vsync,
      ),
    );
  }

  // A new tab ticks; the picked one pressed again does not.
  void _select(int i) {
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected(i);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tile = (_carries ? _under : null) ?? widget.selectedIndex;
    final track = CloudyTileTrack(
      picked: tile,
      ids: _keys,
      fill: CloudyGround.up(context, p),
      corners: CloudyRadii.allNested,
      child: CloudyComings(
        axis: Axis.horizontal,
        builder: (children) => Row(children: children),
        entries: [
          for (final (i, tab) in widget.tabs.indexed)
            (
              id: tab.label,
              child: _TabWord(
                tab,
                key: _keys[i],
                index: i,
                vsync: this,
                picked: i == widget.selectedIndex,
                lit: i == tile,
                held: i == _under,
                autofocus: widget.autofocus && i == widget.selectedIndex,
                onPressed: () => _select(i),
              ),
            ),
        ],
      ),
    );
    // Inside this detector the scroller gets first claim on a sideways drag.
    return CloudyControlFamily(
      child: CloudyReadingOrder(
        child: Listener(
          onPointerDown: _down,
          onPointerUp: _up,
          onPointerCancel: (_) => _cancel(),
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: (d) => _slide(d.globalPosition),
            onHorizontalDragUpdate: (d) => _slide(d.globalPosition),
            onHorizontalDragCancel: _cancel,
            child: CloudyScrollFade(
              axis: Axis.horizontal,
              child: ClipRect(
                clipper: _WithRing(_scroll),
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: track,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tabs on their way to where the picked one is in sight. A finger takes
/// them over; a count that changes on the way does not stop them.
class _OnTheWay extends BallisticScrollActivity {
  _OnTheWay(ScrollActivityDelegate tabs, Simulation way, TickerProvider vsync)
    : super(tabs, way, vsync, false);

  @override
  void applyNewDimensions() {}
}

/// Cuts the tabs where they scroll and leaves the ring of a focused one whole:
/// over and under the line, and past an end that hides no more of them.
class _WithRing extends CustomClipper<Rect> {
  _WithRing(this.scroll) : super(reclip: scroll);

  final ScrollController scroll;

  // The ring and the keyline under it reach this far out of a tab.
  static const double _ring = 5;

  @override
  Rect getClip(Size size) {
    final at = scroll.hasClients ? scroll.position : null;
    final known = at != null && at.hasContentDimensions && at.hasPixels;
    final (before, after) = known
        ? (at.extentBefore, at.extentAfter)
        : (0.0, 0.0);
    final turned = known && at.axisDirection == AxisDirection.left;
    final (left, right) = turned ? (after, before) : (before, after);
    return Rect.fromLTRB(
      left > 0 ? 0 : -_ring,
      -_ring,
      size.width + (right > 0 ? 0 : _ring),
      size.height + _ring,
    );
  }

  @override
  bool shouldReclip(_WithRing oldClipper) => oldClipper.scroll != scroll;
}

class _TabWord extends StatelessWidget {
  const _TabWord(
    this.tab, {
    required this.index,
    required this.vsync,
    required this.picked,
    required this.lit,
    required this.held,
    required this.autofocus,
    required this.onPressed,
    super.key,
  });

  final CloudyTab tab;
  final int index;
  final TickerProvider vsync;
  final bool picked;
  final bool lit;
  final bool held;
  final bool autofocus;
  final VoidCallback onPressed;

  static const double _give = CloudyMotion.sink / CloudyControls.button;
  static CloudyStand _press(double t) =>
      (opacity: 1, scale: 1 - _give * t, turn: 0);

  static const EdgeInsets _inset = EdgeInsets.symmetric(
    horizontal: CloudySpace.loose / 2,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final badge = tab.badge;
    return CloudyPressable(
      onPressed: onPressed,
      autofocus: autofocus,
      button: false,
      selected: picked,
      semanticLabel: badge == null ? tab.label : '${tab.label} $badge',
      pressedFill: const Color(0x00000000),
      groundInset: _inset,
      child: CloudyPickFeedback(
        builder: (context, touch) {
          final touched = touch.down || held;
          final bright = touched || touch.over;
          final still = cloudyReduceMotion(context);
          final word = lit && !(touched && still)
              ? p.accentText
              : bright
              ? p.text
              : p.text3;
          return CloudyPosed(
            to: touched && !still ? (lit ? 1 : -1) : 0,
            at: _press,
            child: CloudyTileSpot(
              index: index,
              inset: _inset,
              child: _label(p, word, badge, bright),
            ),
          );
        },
      ),
    );
  }

  Widget _label(CloudyPalette p, Color word, String? badge, bool bright) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CloudyControls.button),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CloudySpace.inset,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              CloudyTinted(
                vsync: vsync,
                colour: word,
                child: CloudyLetters(
                  style: CloudyType.row,
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    softWrap: false,
                    style: CloudyType.row.copyWith(color: word),
                  ),
                ),
              ),
              if (badge != null)
                CloudyLetters(
                  key: ValueKey(tab.label),
                  style: CloudyType.note,
                  child: CloudyWords(
                    badge,
                    vsync: vsync,
                    glidesWidth: true,
                    maxLines: 1,
                    softWrap: false,
                    style: CloudyType.note.copyWith(
                      color: bright ? p.text : p.text4,
                      fontFeatures: CloudyType.tnum,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
