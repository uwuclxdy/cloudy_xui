// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudySegmented: one of a few short words, the picked one under a thumb of
// ink that slides in a groove. A tap sends the thumb over; a finger drags or
// throws it from one word to the next. thumb_row.dart lays the words out and
// draws them. On iOS 26+ it is Apple's (apple_segmented.dart).
import 'dart:math' as math;

import 'package:cloudy_xui/src/apple_segmented.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/finger.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thumb_row.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the segmented control: a list of short words, one picked,
/// the thumb sliding between them. It is as wide as its words and fills a width
/// it is made to take. In a width too narrow for them the words move closer,
/// then break over up to three lines, and only then end in `…`. Two to four
/// words; more belong in a `CloudySelect`.
///
/// The app holds the pick: one it does not take leans the thumb a little and
/// brings it back.
///
/// The control is one Tab stop, the selected segment. While focus is in the
/// control, every pick (a key, a tap, a screen reader's tap) moves focus onto
/// the picked segment; with focus elsewhere, a pick leaves it there. From a
/// focused segment the arrows pick the next segment and wrap at the ends:
/// ArrowRight the one drawn on the right and ArrowLeft the one drawn on the
/// left, under right-to-left text too, ArrowDown the next index and ArrowUp
/// the previous one. Home and End pick the first and the last segment. A
/// held key's repeats keep stepping. With Alt, Control or Meta held, these
/// keys pass up. As a [CloudyMenu] anchor, ArrowDown and ArrowUp are the
/// menu's, which opens on them, and so are Home and End while it is open
/// (on the drawn menu they reach its rows); ArrowRight and ArrowLeft, and
/// Home and End while it is closed, stay the control's.
class CloudySegmented extends StatefulWidget {
  /// Constructs a [CloudySegmented].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySegmented({
    required this.segments,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.autofocus = false,
    this.busy = false,
  }) : assert(segments.length > 0, 'CloudySegmented: segments is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < segments.length,
         'CloudySegmented: selectedIndex is outside the segments',
       );

  /// The segment labels, sentence case.
  final List<String> segments;

  /// The index of the selected segment.
  final int selectedIndex;

  /// Invoked with the picked index on a tap, a drag, Enter, Space, an arrow,
  /// Home, or End. The control shows [selectedIndex] until the app passes the
  /// pick back. Null switches it off, unless [busy].
  final ValueChanged<int>? onSelected;

  /// Whether the selected segment requests focus on mount.
  final bool autofocus;

  /// Whether the app is still at the last pick, as a busy
  /// `CloudyButton(loading:)`: the same turning ring stands in the thumb, and
  /// a tap, a drag and a key pick nothing, while the control keeps its focus
  /// and its enabled look. Apple's control on iOS 26+ shows no ring.
  final bool busy;

  @override
  State<CloudySegmented> createState() => _CloudySegmentedState();
}

class _CloudySegmentedState extends State<CloudySegmented>
    with TickerProviderStateMixin
    implements CloudyDragged {
  late List<FocusNode> _focusNodes;

  late final CloudyThumb _thumb = CloudyThumb(
    vsync: this,
    on: widget.selectedIndex,
  );

  final GlobalKey<CloudyFingerState> _finger = GlobalKey();
  final GlobalKey _row = GlobalKey();

  RenderCloudyThumbRow get _render =>
      _row.currentContext!.findRenderObject()! as RenderCloudyThumbRow;

  bool get _held => _finger.currentState?.holds ?? false;

  // A busy one looks and reads enabled, as a busy button does.
  bool get _enabled => widget.onSelected != null || widget.busy;
  bool get _live => widget.onSelected != null && !widget.busy;

  // The titles as last built, so a list the app edits in place still reads
  // as new, and an equal new list keeps the one native already shows.
  late List<String> _segments;

  @override
  void initState() {
    super.initState();
    _segments = List.unmodifiable(widget.segments);
    _focusNodes = List.generate(_segments.length, (_) => FocusNode());
    _syncTabStop();
  }

  @override
  void didUpdateWidget(covariant CloudySegmented oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = _segments;
    if (!listEquals(old, widget.segments)) {
      _segments = List.unmodifiable(widget.segments);
    }
    if (old.length != _segments.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(_segments.length, (_) => FocusNode());
      // Other words: the thumb lands, it has nowhere to come from.
      _thumb.at.hold(widget.selectedIndex.toDouble());
    } else if (oldWidget.selectedIndex != widget.selectedIndex && !_held) {
      _thumb.pick(
        context,
        from: oldWidget.selectedIndex,
        to: widget.selectedIndex,
      );
    }
    _syncTabStop();
  }

  // Skipped by Tab, never unfocusable: the arrows and a pick still focus every
  // segment.
  void _syncTabStop() {
    for (var i = 0; i < _focusNodes.length; i++) {
      _focusNodes[i].skipTraversal = i != widget.selectedIndex;
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    _thumb.dispose();
    super.dispose();
  }

  @override
  double get middle => _render.wordRect(_thumb.at.value).center.dx;

  @override
  bool covers(double x) {
    final thumb = _render.wordRect(_thumb.at.value);
    return x >= thumb.left && x <= thumb.right;
  }

  @override
  void stand(double middle) => _thumb.at.hold(_render.wordAt(middle));

  @override
  void reach(double middle) {}

  // A finger lets go faster than this, in px a second: the thumb goes on to
  // the next word on its way, however short the way was.
  static const double _flick = 600;

  @override
  void letGo(double middle, double speed) {
    final share = speed / _render.wordWay;
    final at = _render.wordAt(middle);
    var to = (at + cloudyCarries(share)).round();
    if (speed.abs() >= _flick) {
      to = share > 0 ? math.max(to, at.ceil()) : math.min(to, at.floor());
    }
    to = to.clamp(0, _segments.length - 1);
    _thumb.at.go(
      context,
      to.toDouble(),
      speed: cloudyEasedInto(to - _thumb.at.value, share),
    );
    if (to != widget.selectedIndex) _select(to);
  }

  @override
  void goHome() => _thumb.goHome(context, widget.selectedIndex);

  // A new segment ticks; the selected one pressed again does not. Every pick
  // (a key, a tap, Apple's control, a screen reader's tap) moves focus onto
  // the picked segment while the control holds it, so the next arrow steps
  // from the pick; focus elsewhere stays where it is.
  void _select(int i) {
    if (_focusNodes.any((n) => n.hasFocus)) _focusNodes[i].requestFocus();
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected!(i);
    cloudyOnceAnswered(this, () => _answered(i));
  }

  // The app has kept the word it had: a thumb a finger let go of comes back,
  // and one a tap could not move leans over.
  void _answered(int asked) {
    final home = widget.selectedIndex;
    if (asked == home || _held || _row.currentContext == null) return;
    if (_thumb.at.goal != home) return goHome();
    if (widget.busy || asked >= _segments.length) return;
    final way = asked - home;
    cloudyLean(
      context,
      _thumb.at,
      home: home.toDouble(),
      by: way.sign * math.min(0.3 * way.abs(), _leans / _render.wordWay.abs()),
    );
  }

  // How far a refused tap brings the thumb at the most.
  static const double _leans = 14;

  // One handler above both paths' segments, so each segment's own keys
  // (Enter, Space) stay its own. It steps from the focused segment: a pick the
  // app has not taken yet still moves on from where focus went. Repeats step
  // too.
  KeyEventResult _onArrowKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_enabled) return KeyEventResult.ignored;
    // A chord is the platform's or the app's (Alt+Left is back), never a
    // step; Shift adds no meaning of its own here, so it still steps.
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final from = _focusNodes.indexWhere((n) => n.hasFocus);
    if (from < 0) return KeyEventResult.ignored;
    final right = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => from + right,
      LogicalKeyboardKey.arrowLeft => from - right,
      LogicalKeyboardKey.arrowDown => from + 1,
      LogicalKeyboardKey.arrowUp => from - 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => _focusNodes.length - 1,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    // Under a menu anchor, the keys that open and enter the menu are its own.
    if (CloudyMenuAnchorKeys.menuTakes(context, event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    if (_live) _select(to % _focusNodes.length);
    return KeyEventResult.handled;
  }

  // The segments are one control to a menu anchor around it.
  @override
  Widget build(BuildContext context) => CloudyControlFamily(
    child: CloudyReadingOrder(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onArrowKey,
        child: CloudyNativeSwitchover(
          builder: (context, {required native}) => native
              ? CloudyAppleSegmented(
                  segments: _segments,
                  selectedIndex: widget.selectedIndex,
                  focusNodes: _focusNodes,
                  autofocus: widget.autofocus,
                  enabled: _enabled,
                  onSelected: _live ? _select : null,
                )
              : _drawn(context),
        ),
      ),
    ),
  );

  /// The groove's edge to a word.
  static const double _inset = 3;

  Widget _drawn(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyFinger(
      key: _finger,
      live: _live,
      dragged: () => this,
      builder: (context, down) => CloudyFollow(
        to: _enabled ? 1 : 0,
        moves: false,
        builder: (context, live) => CloudyFollow(
          to: widget.busy ? 1 : 0,
          moves: false,
          builder: (context, opens) => CloudyTurning(
            turns: widget.busy,
            builder: (context, turn) => CloudyThumbRow(
              key: _row,
              thumb: _thumb,
              look: (
                track: p.track,
                ink: p.ink,
                off: p.textDisabled,
                onInk: p.onInk,
              ),
              down: down,
              live: live,
              opens: opens,
              turn: turn,
              inset: _inset,
              least: CloudyControls.inRow - 2 * _inset,
              children: [
                for (var i = 0; i < _segments.length; i++) _word(p, i),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _word(CloudyPalette p, int i) => CloudyPressable(
    onPressed: widget.onSelected == null ? null : () => _select(i),
    busy: widget.busy,
    focusNode: _focusNodes[i],
    autofocus: widget.autofocus && i == widget.selectedIndex,
    semanticLabel: _segments[i],
    button: false,
    selected: i == widget.selectedIndex,
    corners: CloudyRadii.pillAll,
    pressedFill: const Color(0x00000000),
    child: CloudyThumbWord(
      _segments[i],
      live: _live,
      rest: _enabled ? p.text4 : p.textDisabled,
      lit: p.text,
    ),
  );
}
