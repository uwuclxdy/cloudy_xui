// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu: the popover menu (components.css `.popover-menu`, `.menu-item`,
// `.menu-divider`, overlays.md §Popover / menu, ui.js `initPopovers`). A
// CloudyPopover hung 4px under its anchor on the start edge, at least 180
// wide and as wide as its widest row, flipped up 4px over the anchor when the
// window has no room below it. Rows sit in the panel's 4px gutter on a 2px
// lane, --r-1 in every state, the first row's top and the last row's bottom
// at --r-2 less the gutter, concentric with the panel's own corners; 8px /
// 10px padding, 40 tall on a coarse
// pointer: --text-2 at rest, --text on --surface-2 under the pointer and on
// the focused row (plus the inset accent ring under keyboard focus); a danger
// row reads --danger and its hover and focus mix 10% of it onto the panel's
// tone; a row with no action is inert in --text-disabled. A checkbox row
// (`.menu-item.checkbox-label`, components.md §Filter bar's picker) leads
// with the checkbox family's own box and gives 2px of its block padding
// back (`.filter-menu .menu-item`: the box already pads the row); it is a
// menu item checkbox carrying the checked state, and it toggles and stays
// open.
//
// The keys are the WAI-ARIA menu-button pattern the web's controller runs:
// the anchor is the one Tab stop and the rows take focus by script only.
// Enter, Space or ArrowDown on the anchor open the menu on the first row,
// ArrowUp on the last; a pointer open leaves focus on the anchor and the
// first ArrowDown or ArrowUp moves it in, as Home and End do (an anchor with
// keys of its own, the segmented control, keeps every other key). In the
// rows the arrows walk and wrap (past the dividers and the inert rows),
// Home / End land on the ends, Enter / Space
// fire the row and close (a checkbox row toggles, keeps the menu open and
// focus on itself, as a tap does), Escape closes and returns focus to the
// anchor, Tab
// closes and moves focus on from it. A press outside closes it, and so does
// Android back, ahead of the page under it (panel_back.dart). The open
// state is the app's. The entrance is `popover-in` from the edge nearest the
// anchor; a flipped menu rises in from below and sinks out to it.
//
// On iOS 26+ (Liquid Glass, Reduce Transparency or not) the menu is Apple's
// own UIMenu (`ios/.../NativeMenu.swift`), so the panel above never shows
// there. Each open sends the rows as data with the anchor's painted rect
// (`presentMenu` on the plugin's channel); Apple groups the rows between
// dividers, draws the destructive and disabled ones, and the reply is the
// pick as `{index, version}`, or null as it starts to close with no pick
// (its close animation still running natively). Rows the
// app changes while it is up go to it as the next version (`updateMenu`); a
// pick runs only from the version last sent, while the app's row still reads
// as the one sent, and a pick from earlier rows closes it quietly. The app
// closing it sends `dismissMenu`; the app opening it again (or keeping it
// open) inside its own `onOpenChanged(false)` presents it again, once. A
// present UIKit declines replies `declined`: the app hears a close with no
// pick and nothing is reported or presented again. A pick returns focus to
// the anchor; a close with no pick leaves it where it is. A menu with no row
// never presents. The rows keep Apple's font: UIKit takes none for a menu
// row.
//
// A checkbox row goes with its `checked` state, and Apple draws its
// checkmark and keeps the menu up when it is touched. Native flips and
// redraws the row inside the touch's own action, so the check never waits on
// Dart, then reports `menuToggled {id, index, version, checked}` on the
// plugin's channel; the present's reply stays open until the menu closes. A
// toggle runs only for the present that is up, from the version last sent,
// on a checkbox row that still reads as the one sent, flipping the state Dart
// sent; the flipped rows are then what native shows, so the app's rebuild
// taking the toggle sends nothing. Every other toggle of the present that is
// up runs nothing and sends the app's rows again under the next version,
// since native already drew it; so does an app's rebuild still showing a
// row's old state. An app that ignores a toggle without rebuilding leaves
// native's check showing until the menu closes.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/popover.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A menu hanging under its anchor; on iOS 26+, Apple's own menu growing
/// out of it, with the same rows.
///
/// ```dart
/// CloudyMenu(
///   open: open,
///   onOpenChanged: (value) => setState(() => open = value),
///   anchor: CloudyButton(
///     label: 'Actions',
///     onPressed: () => setState(() => open = !open),
///   ),
///   items: [
///     CloudyMenuItem(label: 'Rename', onPressed: rename),
///     const CloudyMenuDivider(),
///     CloudyMenuItem(label: 'Delete', danger: true, onPressed: delete),
///   ],
/// )
/// ```
///
/// The [anchor] toggles [open] through the app; the menu asks the app to
/// open it from ArrowDown or ArrowUp, on a `CloudySegmented` anchor too, and
/// to close it from a row, Escape, Tab or a press outside. On Android, back
/// (the button, or a committed back gesture) with the menu open asks the app
/// to close it as a press outside does, and leaves the page under it. A
/// screen reader's action on a control outside the menu and its anchor is a
/// press outside too, and its close runs after the control's own handler,
/// so a merged anchor's toggle stays shut: a control outside the menu whose
/// handler opens it leaves it closed under a screen reader, where a finger's
/// tap leaves it open. A pop sent from a row, a checkbox row's toggle, a
/// screen reader's action on another control (after an await too), or a
/// route pushed over the page leaves the page; any other pop of the menu's
/// route while it is open (a timer's, a stream's, a checkbox row's toggle's
/// after an await) closes the menu the same way instead. A [PopScope] or
/// `WillPopScope` vetoing that route's pop hears back first, and the menu
/// stays open. While it is open, `Navigator.canPop` reads true on a first
/// route. A menu mounted above the app's [Navigator], or kept open by the
/// app after asking to close, leaves back to the navigator.
///
/// A checkbox row ([CloudyMenuItem.checked]) toggles and keeps the menu
/// open:
///
/// ```dart
/// CloudyMenuItem(
///   label: 'live',
///   checked: statuses.contains('live'),
///   onToggled: (on) => setState(
///     () => on ? statuses.add('live') : statuses.remove('live'),
///   ),
/// )
/// ```
class CloudyMenu extends StatefulWidget {
  /// Constructs a [CloudyMenu].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenu({
    required this.open,
    required this.onOpenChanged,
    required this.anchor,
    required this.items,
    super.key,
    this.semanticLabel,
  });

  /// Whether the menu is open.
  final bool open;

  /// Asks the app to open or close the menu.
  final ValueChanged<bool> onOpenChanged;

  /// The control that opens the menu: exactly one, and the menu's one Tab
  /// stop. Its semantics node reads expanded while [open] holds, except a
  /// `CloudySegmented`, `CloudyTabs` or `CloudyTabBar` anchor's: it keeps a
  /// node per segment or tab and a Tab stop per tab (a segmented control's
  /// one stop is its selected segment; Apple's tab bar on iOS 26+ only its
  /// platform view's node, and no Tab stop), so its open state is visual
  /// only for screen readers. An
  /// anchor holding two controls that each build a semantics node of their
  /// own (every package control does) fails in debug once semantics is built;
  /// `CloudyTooltip.child` says what that check counts and what it misses.
  final Widget anchor;

  /// The rows: [CloudyMenuItem]s and [CloudyMenuDivider]s.
  final List<CloudyMenuEntry> items;

  /// The open menu's accessible name (the web's `aria-label` on
  /// `role="menu"`); null names none. The drawn menu's only: Apple's menu on
  /// iOS 26+ is sent none.
  final String? semanticLabel;

  @override
  State<CloudyMenu> createState() => _CloudyMenuState();
}

/// One entry of a [CloudyMenu]'s items: a [CloudyMenuItem] or a
/// [CloudyMenuDivider], and nothing else, so every menu can go to Apple's
/// own as data.
sealed class CloudyMenuEntry extends StatelessWidget {
  /// Constructs an entry.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenuEntry({super.key});
}

/// One row of a [CloudyMenu].
class CloudyMenuItem extends CloudyMenuEntry {
  /// Constructs a row.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenuItem({
    required this.label,
    super.key,
    this.onPressed,
    this.icon,
    this.danger = false,
    this.checked,
    this.onToggled,
  }) : assert(
         checked == null || onPressed == null,
         'CloudyMenuItem: a checkbox row toggles through onToggled and keeps '
         'the menu open; onPressed belongs to a row that closes it',
       ),
       assert(
         checked != null || onToggled == null,
         'CloudyMenuItem: onToggled belongs to a checkbox row; pass checked',
       );

  /// The row's label.
  final String label;

  /// Runs the row's action; the menu closes first. Null makes the row inert:
  /// no hover, no focus, no action. A checkbox row takes [onToggled]
  /// instead.
  final VoidCallback? onPressed;

  /// Non-null makes the row a checkbox (`.menu-item.checkbox-label`): the
  /// checkbox family's own box, ticked while true, announced as a menu item
  /// checkbox with this state. A tap, Enter or Space toggles it and the menu
  /// stays open, focus on the row; a press outside, Escape and Tab still
  /// close it. The state is the app's: the row shows the [checked] it is
  /// given next.
  ///
  /// Apple's menu on iOS 26+ draws a toggle at once, before the app hears
  /// it. An app taking the toggle, now or after an await, changes nothing
  /// there; one rebuilding with the old state puts Apple's row back on it;
  /// one that ignores the toggle without rebuilding leaves Apple's flipped
  /// check showing until the menu closes. An app taking it after an await
  /// while something else rebuilds the menu during that await (a clock, a
  /// stream, a parent) sees the check blink back once: that rebuild still
  /// shows the old state, so it puts Apple's row back until the app's own
  /// rebuild ticks it again.
  ///
  /// The row pads 6px above and below where a plain row pads 8, as the
  /// web's checkbox row and menu row do, so a menu mixing both lays its rows
  /// out at two heights.
  final bool? checked;

  /// Hears a checkbox row's new state. Null makes the row inert: no hover,
  /// no focus, no toggle.
  final ValueChanged<bool>? onToggled;

  // Whether the row acts: a checkbox row through onToggled, any other
  // through onPressed.
  bool get _acts => checked == null ? onPressed != null : onToggled != null;

  /// The 14px leading glyph, in the row's own colour.
  final CloudyIcons? icon;

  /// A destructive row (`.menu-item.danger`).
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RowScope>();
    if (scope == null) {
      throw FlutterError(
        'CloudyMenuItem outside a CloudyMenu.\n'
        'A menu row takes its focus and its close from the menu: pass it in '
        "a CloudyMenu's items.",
      );
    }
    return _Row(item: this, scope: scope);
  }
}

/// The 1px --line-soft rule between two runs of rows.
class CloudyMenuDivider extends CloudyMenuEntry {
  /// Constructs a divider.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenuDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // 1px and not 3: the 2px lane adds the rest on each side.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: SizedBox(height: 1, child: ColoredBox(color: p.lineSoft)),
    );
  }
}

class _RowScope extends InheritedWidget {
  /// Constructs one row's scope.
  // ignore: unnecessary_type_name_in_constructor
  const _RowScope({
    required this.menu,
    required this.node,
    required this.corners,
    required super.child,
  });

  final _CloudyMenuState menu;
  final FocusNode node;

  /// The row's band corners: r1, or concentric with the panel's on a side
  /// the row meets the panel's own corners.
  final BorderRadius corners;

  @override
  bool updateShouldNotify(_RowScope oldWidget) =>
      oldWidget.menu != menu ||
      oldWidget.node != node ||
      oldWidget.corners != corners;
}

/// How many entries of earlier rows the open Apple's menu of [state] keeps
/// for reading a late pick. Internal.
@visibleForTesting
int debugCloudyMenuHistory(State<CloudyMenu> state) =>
    (state as _CloudyMenuState)._sent?.earlier.length ?? 0;

/// The rows an open Apple's menu was sent: the last ones whole, under their
/// version (0 at the present, one more per update), and for every version
/// before only what a late pick from it is read against, its pickable rows
/// (enabled, and no checkbox row, which never closes the menu), one entry
/// per run of versions that share them, so a label ticking while the menu is
/// up keeps one entry. The last rows native acknowledged stay whole too: an
/// update that fails takes back every version after them, so the rows
/// Apple's menu still shows are the last again, and a pick naming a version
/// taken back reads as one never sent. A toggle native drew flips the last
/// rows in place, under their version.
final class _SentRows {
  /// Starts at version 0 with the rows the present sent.
  // ignore: unnecessary_type_name_in_constructor
  _SentRows(this.rows) : _acked = (rows: rows, version: 0);

  List<Map<String, Object?>> rows;
  int version = 0;
  final List<({int from, Set<int> pickable})> earlier = [];
  // Versions are never reused, a withdrawn one included.
  int _numbered = 0;
  ({List<Map<String, Object?>> rows, int version}) _acked;
  // The rows of each update native has not answered yet.
  final Map<int, List<Map<String, Object?>>> _pending = {};
  final Set<int> _withdrawn = {};

  /// Makes [next] the last rows sent, under the next version.
  void add(List<Map<String, Object?>> next) {
    final pickable = _pickableOf(rows);
    // A run of versions sharing the same pickable rows keeps one entry.
    if (!setEquals(earlier.lastOrNull?.pickable, pickable)) {
      earlier.add((from: version, pickable: pickable));
    }
    rows = next;
    version = ++_numbered;
    _pending[version] = next;
  }

  /// Native showed [shown], an update's version.
  void ack(int shown) {
    final acked = _pending.remove(shown);
    if (acked != null && shown > _acked.version) {
      _acked = (rows: acked, version: shown);
    }
  }

  /// Takes back [failed], an update native never showed. Once no later
  /// update is in flight, the rows native last acknowledged are the last
  /// again and every version after them is taken back.
  void withdraw(int failed) {
    _pending.remove(failed);
    _withdrawn.add(failed);
    if (failed != version) return;
    rows = _acked.rows;
    version = _acked.version;
    _withdrawn.addAll(_pending.keys);
    _pending.clear();
    earlier.removeWhere((run) => run.from >= version);
  }

  /// Native flipped checkbox row [index] of the last rows to [checked] and
  /// drew it: those rows are what it shows now, so the version it named is
  /// one it has.
  void toggled(int index, {required bool checked}) {
    rows = [
      for (final (i, row) in rows.indexed)
        if (i == index) {...row, 'checked': checked} else row,
    ];
    _pending.remove(version);
    _acked = (rows: rows, version: version);
  }

  /// Whether [index] names a pickable row of [version], one these rows had.
  bool pickable(int index, int version) {
    if (version == this.version) {
      return index >= 0 && index < rows.length && _picks(rows[index]);
    }
    if (version < 0 || version > this.version) return false;
    if (_withdrawn.contains(version)) return false;
    return earlier
        .lastWhere((run) => run.from <= version)
        .pickable
        .contains(index);
  }

  static bool _picks(Map<String, Object?> row) =>
      row['enabled'] == true && !row.containsKey('checked');

  static Set<int> _pickableOf(List<Map<String, Object?>> rows) => {
    for (final (i, row) in rows.indexed)
      if (_picks(row)) i,
  };
}

class _CloudyMenuState extends State<CloudyMenu>
    with SingleTickerProviderStateMixin {
  OverlayPortalController _portal = OverlayPortalController();
  // The web keeps `.popover`'s fade under reduced motion, so the OS
  // disable-animations flag must not cut it to the 5% a normal controller
  // runs under it.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);
  final FocusNode _wrapper = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
    debugLabel: 'CloudyMenu',
  );
  final List<FocusNode> _rows = [];
  late final CloudyPanelBack _back = CloudyPanelBack(_closeOutside);
  // A native anchor (iOS 26+) takes the open state as its own.
  final CloudyNativeChildren _natives = CloudyNativeChildren();
  bool _closing = false;
  bool _asked = false;
  bool _mounted = false;
  CloudyMove _entrance = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );
  bool _up = false;
  bool _pointerOnAnchor = false;

  /// The row an arrow key asked the next open to focus: 0 the first, -1 the
  /// last.
  int? _pending;

  // Apple's menu (iOS 26+): each open counts one present, numbered across
  // every menu so native closes and updates only the one it names, and a
  // reply landing after the app closed it, or after a newer open, runs
  // nothing. [_live] is the open being presented, null while none is;
  // [_sent] is the rows native was sent for it, once it has them.
  static const MethodChannel _channel = MethodChannel('cloudy_xui');
  static int _presents = 0;
  int? _live;
  _SentRows? _sent;
  // Native shows one present at a time, so its toggle reports go to the menu
  // that sent the last one; the present id decides whether they run.
  static _CloudyMenuState? _shown;
  // Set from native's clean close the app rebuilt in answer to, until the
  // end of that frame.
  bool _reopen = false;
  // Heard only while ours is drawn on iOS, where the probe may still answer.
  CloudyGlassSupport? _support;

  List<CloudyMenuItem> get _items =>
      widget.items.whereType<CloudyMenuItem>().toList();

  @override
  void initState() {
    super.initState();
    _syncRows();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _back.sync();
    // The first open reads the platform and reduced motion, which initState
    // cannot.
    if (_mounted) return;
    _mounted = true;
    if (widget.open) _show(focus: false);
  }

  @override
  void didUpdateWidget(CloudyMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRows();
    if (widget.open && oldWidget.open) {
      // Apple's menu closed and the app, answering, kept it open in that
      // frame: the open is the app's, so it presents again ([_armReopen]).
      if (_reopen && _live == null && cloudyNativeApple()) {
        _show(focus: false);
      } else {
        _update();
      }
    }
    if (widget.open != oldWidget.open) {
      if (widget.open) {
        _show(focus: true);
      } else {
        _dismiss();
        _hide();
      }
    }
  }

  @override
  void dispose() {
    _back.release();
    _unlisten();
    _dismiss();
    if (identical(_shown, this)) _shown = null;
    _clock.dispose();
    _wrapper.dispose();
    _natives.dispose();
    for (final node in _rows) {
      node.dispose();
    }
    super.dispose();
  }

  // The probe answers after a menu drew ours (the app's first frame waits on
  // it, up to its limit): the panel goes at once, closing or not, and an open
  // one hands the open to Apple's menu.
  void _onSupport() {
    if (!_portal.isShowing || !cloudyNativeApple()) return;
    _unlisten();
    if (_focusInRows) _anchorNode?.requestFocus();
    _clock.stop();
    _portal.hide();
    final open = widget.open && !_closing;
    _closing = false;
    if (open) _show(focus: false);
  }

  void _listen() {
    final iOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (_support != null || !iOS) return;
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
  }

  void _unlisten() {
    _support?.removeListener(_onSupport);
    _support = null;
  }

  void _syncRows() {
    final count = _items.length;
    while (_rows.length < count) {
      _rows.add(FocusNode(skipTraversal: true, debugLabel: 'CloudyMenuItem'));
    }
    while (_rows.length > count) {
      _rows.removeLast().dispose();
    }
  }

  /// The indices of the rows that act.
  List<int> get _enabled => [
    for (final (i, item) in _items.indexed)
      if (item._acts) i,
  ];

  bool get _focusInRows => _rows.any((node) => node.hasFocus);

  int get _focusedRow => _rows.indexWhere((node) => node.hasFocus);

  /// The anchor's own focus node: the focusable node under the menu that is
  /// a Tab stop (the rows never are).
  FocusNode? get _anchorNode => _wrapper.descendants
      .where((node) => node.canRequestFocus && !node.skipTraversal)
      .firstOrNull;

  void _show({required bool focus}) {
    _asked = false;
    if (cloudyNativeApple()) {
      // Apple's menu moves its own focus.
      _pending = null;
      unawaited(_present());
      return;
    }
    _closing = false;
    _listen();
    if (!_portal.isShowing) _portal = OverlayPortalController()..show();
    _back.hold(context);
    final reduce = cloudyReduceMotion(context);
    _entrance = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: reduce,
    );
    _clock
      ..duration = _entrance.duration
      ..forward(from: 0);
    // A pointer open leaves focus on the anchor; every other open moves it
    // into the rows, on the row an arrow asked for or the first.
    final target = _pending ?? (focus && !_pointerOnAnchor ? 0 : null);
    _pending = null;
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open) _focusRow(target);
    });
  }

  void _hide() {
    if (!_portal.isShowing || _closing) return;
    _closing = true;
    _back.release();
    _clock
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
    // Focus never stays on a row the exit is about to remove.
    if (_focusInRows) _anchorNode?.requestFocus();
  }

  void _onStatus(AnimationStatus status) {
    if (_closing && status == AnimationStatus.completed) {
      _portal.hide();
      _unlisten();
      setState(() => _closing = false);
    }
  }

  /// Presents Apple's menu from the anchor's rect, the rows as data, and
  /// runs the row native replies with.
  Future<void> _present() async {
    final present = _live = ++_presents;
    _sent = null;
    // A glyph that fails to render is reported there; its row shows none.
    for (
      var icons = _unrendered(widget.items);
      icons.isNotEmpty;
      icons = _unrendered(widget.items)
    ) {
      await cloudyBarGlyphs(icons);
      if (!mounted || _live != present) return;
    }
    // The anchor has its rect once the frame is laid out: a menu mounted
    // open presents after its first frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _live != present) return;
    if (!widget.items.any((entry) => entry is CloudyMenuItem)) {
      // Apple's menu with no row would show nothing to pick or to close.
      _live = null;
      cloudyRunAppCallback(
        "while closing a menu with no row for Apple's menu to show",
        _askClose,
      );
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final shown = _data(widget.items);
    _sent = _SentRows(shown);
    _shown = this;
    cloudyMenuToggled = _routeToggle;
    Object? reply;
    var answered = true;
    try {
      reply = await _channel.invokeMethod<Object?>('presentMenu', {
        'id': present,
        'anchor': {
          'x': rect.left,
          'y': rect.top,
          'width': rect.width,
          'height': rect.height,
        },
        'items': shown,
        'dark': Theme.of(context).brightness == Brightness.dark,
      });
    } on Exception catch (error, stack) {
      answered = false;
      // A present UIKit declined showed no menu: the app hears a close with
      // no pick, as for any failed present, but nothing is reported.
      if (error is! PlatformException || error.code != 'declined') {
        cloudyReport(
          error,
          stack,
          "while presenting Apple's menu; the menu closes",
        );
      }
    }
    if (!mounted || _live != present) return;
    _onReply(reply);
    if (answered && mounted && _rebuiltInAnswer) _armReopen();
  }

  // Whether the app asked to rebuild while it heard the close: a widget
  // above the menu is dirty, as the app's own `setState` in
  // `onOpenChanged` leaves it. An app answering later (after an await)
  // leaves none.
  bool get _rebuiltInAnswer {
    var dirty = false;
    context.visitAncestorElements((element) {
      dirty = element.dirty;
      return !dirty;
    });
    return dirty;
  }

  // Native's close of a menu that presented lets the app open it again in
  // answer: when the app rebuilt while it heard the close, its rebuild in
  // that frame keeping `open` true with no menu up presents again. The
  // chance ends with that frame, so a close the app ignores or answers
  // after an await, a menu with no row, a declined present and a failed one
  // never present again on a later rebuild.
  void _armReopen() {
    _reopen = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _reopen = false)
      ..scheduleFrame();
  }

  // Native's reply names a row of one version of the rows it was sent. The
  // row runs only from the version last sent, while the app's row still
  // reads as the one sent; a pick from rows that changed under the user's
  // finger closes quietly, native having been faithful. The app's callbacks
  // run off the reply, outside any gesture, so the menu reports their throws.
  void _onReply(Object? reply) {
    final sent = _sent!;
    _live = null;
    _sent = null;
    if (reply case {'index': final int index, 'version': final int version}
        when sent.pickable(index, version)) {
      final current = version == sent.version;
      if (current ? _liveRow(index, sent.rows[index]) : null case final item?) {
        cloudyRunAppCallback(
          "while running the row picked in Apple's menu",
          () => _activate(item),
        );
      } else {
        _closeUnpicked();
      }
      return;
    }
    if (reply != null) {
      cloudyReport(
        FormatException(
          'presentMenu replied ${cloudyRepr(reply)}, not {index, version} '
          'naming an enabled row that is no checkbox, of a version of the '
          'rows sent (0 to '
          '${sent.version})',
        ),
        StackTrace.current,
        "while reading the row picked in Apple's menu; no row runs and the "
        'menu closes',
      );
    }
    // A close with no pick (a press outside) leaves focus where it is, as a
    // press outside ours does.
    _closeUnpicked();
  }

  void _closeUnpicked() => cloudyRunAppCallback(
    "while closing the menu with no row of Apple's menu run",
    _askClose,
  );

  CloudyMenuItem? _liveRow(int index, Map<String, Object?> shown) {
    final items = widget.items;
    if (index >= items.length) return null;
    final item = items[index];
    return item is CloudyMenuItem && _sameEntry(_entryData(item), shown)
        ? item
        : null;
  }

  static void _routeToggle(Object? arguments) => _shown?._onToggled(arguments);

  // Native's report of a checkbox row it flipped and drew. It runs the row
  // only for the present that is up, from the version last sent, on a
  // checkbox row that still reads as the one sent (its state aside: the
  // app's rebuild for an earlier toggle may still be due), flipping the state
  // Dart sent. A toggle from an earlier present names a menu that has gone;
  // every other one leaves native showing a flip the app never heard, so the
  // app's rows go again under the next version. The present's reply stays
  // open.
  void _onToggled(Object? raw) {
    if (raw case {
      'id': final int id,
      'index': final int index,
      'version': final int version,
      'checked': final bool checked,
    }) {
      final present = _live;
      final sent = _sent;
      if (id != present || sent == null) return;
      final row =
          version == sent.version && index >= 0 && index < sent.rows.length
          ? sent.rows[index]
          : null;
      final item = switch (row) {
        {'enabled': true, 'checked': final bool was} when was != checked =>
          _liveCheckRow(index, row),
        _ => null,
      };
      final run = item?.onToggled;
      if (run == null) {
        if (version > sent.version) {
          cloudyReport(
            FormatException(
              'menuToggled named version $version, past the last sent '
              '(${sent.version})',
            ),
            StackTrace.current,
            "while reading a row toggled in Apple's menu; no row runs and "
            "the app's rows go again",
          );
        }
        _update(force: true);
        return;
      }
      // The flip is what native shows now: the app's next rebuild sends
      // nothing if it took the toggle, and corrects native if it still shows
      // the old state; an app taking it after an await never blinks it off.
      sent.toggled(index, checked: checked);
      cloudyRunAppCallback(
        "while running the row toggled in Apple's menu",
        () => run(checked),
      );
      return;
    }
    cloudyReport(
      FormatException(
        'menuToggled sent ${cloudyRepr(raw)}, not {id: int, index: int, '
        'version: int, checked: bool}',
      ),
      StackTrace.current,
      "while reading a row toggled in Apple's menu; no row runs",
    );
  }

  CloudyMenuItem? _liveCheckRow(int index, Map<String, Object?> shown) {
    final items = widget.items;
    if (index >= items.length) return null;
    final item = items[index];
    if (item is! CloudyMenuItem || item.checked == null) return null;
    final live = {..._entryData(item)}..remove('checked');
    return _sameEntry(live, {...shown}..remove('checked')) ? item : null;
  }

  /// Sends Apple's menu the app's rows when they changed while it is up, or
  /// whatever they are when [force]d.
  void _update({bool force = false}) {
    final present = _live;
    final sent = _sent;
    if (present == null || sent == null) return;
    final shown = sent.rows;
    final icons = _unrendered(widget.items);
    if (icons.isNotEmpty) {
      unawaited(
        cloudyBarGlyphs(icons).then((_) {
          if (mounted && _live == present) _update(force: force);
        }),
      );
      return;
    }
    final rows = _data(widget.items);
    if (!force &&
        rows.length == shown.length &&
        rows.indexed.every((e) => _sameEntry(e.$2, shown[e.$1]))) {
      return;
    }
    if (!widget.items.any((entry) => entry is CloudyMenuItem)) {
      // No row left to pick: Apple's menu closes, and so does the app's.
      _dismiss();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _askClose();
      });
      return;
    }
    sent.add(rows);
    final version = sent.version;
    unawaited(
      _channel
          .invokeMethod<void>('updateMenu', {
            'id': present,
            'version': version,
            'items': rows,
          })
          .then(
            (_) => sent.ack(version),
            onError: (Object error, StackTrace stack) {
              cloudyReport(
                error,
                stack,
                "while updating Apple's menu's rows; it keeps the rows it "
                'showed',
              );
              sent.withdraw(version);
            },
          ),
    );
  }

  /// Closes Apple's menu, once native has it, for the app closing it; its
  /// reply then runs nothing.
  void _dismiss() {
    final present = _live;
    final sent = _sent != null;
    _live = null;
    _sent = null;
    if (!sent) return;
    unawaited(
      _channel
          .invokeMethod<void>('dismissMenu', {'id': present})
          .catchError(
            (Object error, StackTrace stack) =>
                cloudyReport(error, stack, "while dismissing Apple's menu"),
          ),
    );
  }

  static Set<CloudyIcons> _unrendered(List<CloudyMenuEntry> items) => {
    for (final entry in items)
      if (entry case CloudyMenuItem(:final icon?)
          when !cloudyBarGlyphSettled(icon))
        icon,
  };

  static List<Map<String, Object?>> _data(List<CloudyMenuEntry> items) => [
    for (final entry in items) _entryData(entry),
  ];

  // Two rows as native shows them: a glyph compares by its bytes.
  static bool _sameEntry(Map<String, Object?> a, Map<String, Object?> b) =>
      a.length == b.length &&
      a.entries.every(
        (e) => switch ((e.value, b[e.key])) {
          (final Uint8List x, final Uint8List y) => listEquals(x, y),
          (final x, final y) => x == y && b.containsKey(e.key),
        },
      );

  static Map<String, Object?> _entryData(CloudyMenuEntry entry) =>
      switch (entry) {
        final CloudyMenuItem item => {
          'label': item.label,
          'destructive': item.danger,
          'enabled': item._acts,
          'icon': switch (item.icon) {
            final icon? => cloudyBarGlyph(icon),
            null => null,
          },
          'checked': ?item.checked,
        },
        CloudyMenuDivider() => const {'divider': true},
      };

  void _askOpen() {
    if (widget.open && !_closing) return;
    widget.onOpenChanged(true);
  }

  void _askClose() {
    if (!widget.open || _closing || _asked) return;
    _asked = true;
    // Back is the navigator's again before a row's action runs, so a pop it
    // sends reaches the page.
    _back.release();
    widget.onOpenChanged(false);
  }

  /// Focuses the enabled row [index] counts to, wrapping: 0 the first, -1
  /// the last.
  void _focusRow(int index) {
    final enabled = _enabled;
    // Apple's menu has no rows here to focus.
    if (enabled.isEmpty || !_portal.isShowing) return;
    final at = (index % enabled.length + enabled.length) % enabled.length;
    _rows[enabled[at]].requestFocus();
  }

  /// Moves focus [step] enabled rows on from the focused one, wrapping.
  void _walk(int step) {
    final enabled = _enabled;
    final from = enabled.indexOf(_focusedRow);
    _focusRow(from < 0 ? (step > 0 ? 0 : -1) : from + step);
  }

  void _closeToAnchor() {
    _askClose();
    _anchorNode?.requestFocus();
  }

  void _activate(CloudyMenuItem item) {
    final action = item.onPressed;
    if (action == null) return;
    _closeToAnchor();
    action();
  }

  // A checkbox row toggles in place: the menu stays open, and focus lands on
  // the row a pointer toggled, as the web's row takes it from its box.
  void _toggle(BuildContext row, CloudyMenuItem item, FocusNode node) {
    final (checked, run) = (item.checked, item.onToggled);
    if (checked == null || run == null) return;
    cloudySelectionTick(row);
    node.requestFocus();
    // The menu stays open, but a pop the toggle sends reaches the page.
    _back.letGo();
    run(!checked);
  }

  bool get _openNow => widget.open && !_closing;

  // The keys the anchor takes while focus is on it, before an anchor control
  // that has keys of its own (CloudyMenuAnchorKeys) acts on them.
  bool _anchorTakes(LogicalKeyboardKey key) {
    if (_focusInRows) return false;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      return true;
    }
    return _openNow &&
        (key == LogicalKeyboardKey.home ||
            key == LogicalKeyboardKey.end ||
            key == LogicalKeyboardKey.escape);
  }

  // Focus is on the anchor: the closed keys open, an open menu takes focus
  // into its rows on the first ArrowDown, ArrowUp, Home or End.
  KeyEventResult _onAnchorKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (!_anchorTakes(key)) {
      // Tab closes and lets focus move on as it would.
      if (!_focusInRows && _openNow && key == LogicalKeyboardKey.tab) {
        _askClose();
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final target = key == LogicalKeyboardKey.arrowDown ? 0 : -1;
      if (_openNow) {
        _focusRow(target);
      } else {
        _pending = target;
        _askOpen();
      }
    } else if (key == LogicalKeyboardKey.escape) {
      _askClose();
    } else {
      _focusRow(key == LogicalKeyboardKey.home ? 0 : -1);
    }
    return KeyEventResult.handled;
  }

  // Focus is on a row: Enter and Space are the row's own (CloudyPress).
  KeyEventResult _onMenuKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _walk(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _walk(-1);
    } else if (key == LogicalKeyboardKey.home) {
      _focusRow(0);
    } else if (key == LogicalKeyboardKey.end) {
      _focusRow(-1);
    } else if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _closeToAnchor();
    } else if (key == LogicalKeyboardKey.tab) {
      if (event is! KeyDownEvent) return KeyEventResult.handled;
      final back = HardwareKeyboard.instance.isShiftPressed;
      final anchor = _anchorNode;
      _closeToAnchor();
      // Tab moves on from the anchor, as it does from the web's button once
      // the menu is gone; it runs once the anchor holds focus.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (anchor == null || !anchor.hasFocus) return;
        if (back) {
          anchor.previousFocus();
        } else {
          anchor.nextFocus();
        }
      });
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // A screen reader's tap or long press reaches the tap region too, as a
  // press at its node's centre, before the node's own handler runs: an
  // anchor an app merges into a larger node would toggle the menu open again
  // right after this close. The close runs once the event's handlers have; a
  // pointer's tap lands on a later event, so it sees no difference.
  void _onOutside(PointerDownEvent event) => scheduleMicrotask(() {
    if (!mounted) return;
    cloudyRunAppCallback(
      'while closing the menu on a press outside it',
      _closeOutside,
    );
  });

  // A press outside, and Android back.
  void _closeOutside() {
    if (!widget.open || _closing) return;
    final inRows = _focusInRows;
    _askClose();
    if (inRows) _anchorNode?.requestFocus();
  }

  void _setUp(bool up) {
    if (up == _up) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && up != _up) setState(() => _up = up);
    });
  }

  static const Radius _rowCorner = Radius.circular(CloudyRadii.r1);

  // A row meeting the panel's corner shares its centre across the 4px
  // gutter, so the panel's clip leaves its band whole.
  static const Radius _edgeCorner = Radius.circular(
    CloudyRadii.r2 - CloudySpace.s1,
  );

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo info) {
    final reduce = cloudyReduceMotion(context);
    final trigger = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final rows = <Widget>[];
    final items = widget.items;
    var row = 0;
    for (var i = 0; i < items.length; i++) {
      final child = items[i];
      rows.add(
        child is CloudyMenuItem
            ? _RowScope(
                menu: this,
                node: _rows[row++],
                corners: BorderRadius.vertical(
                  top: i == 0 ? _edgeCorner : _rowCorner,
                  bottom: i == items.length - 1 ? _edgeCorner : _rowCorner,
                ),
                child: child,
              )
            : child,
      );
    }
    return CustomSingleChildLayout(
      delegate: _MenuLayout(
        trigger: trigger,
        rtl: Directionality.of(context) == TextDirection.rtl,
        onFlip: _setUp,
      ),
      child: _back.inside(
        TapRegion(
          groupId: this,
          child: cloudyPanelMotion(
            clock: _clock,
            closing: _closing,
            reduce: reduce,
            entrance: _entrance,
            enter: _up ? CloudyPanelMove.rise : CloudyPanelMove.popover,
            exit: _up ? CloudyPanelMove.sink : CloudyPanelMove.popover,
            origin: _up
                ? AlignmentDirectional.bottomStart
                : AlignmentDirectional.topStart,
            child: Semantics(
              key: const ValueKey('cloudyMenuPanel'),
              role: SemanticsRole.menu,
              label: widget.semanticLabel,
              explicitChildNodes: true,
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: _onMenuKey,
                child: CloudyPopover.still(
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.all(CloudySpace.s1),
                      child: IntrinsicWidth(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 2,
                          children: rows,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _wrapper,
      onKeyEvent: _onAnchorKey,
      child: TapRegion(
        groupId: this,
        onTapOutside: _onOutside,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _pointerOnAnchor = true,
          onPointerUp: (_) => _pointerEnded(),
          onPointerCancel: (_) => _pointerEnded(),
          child: OverlayPortal.overlayChildLayoutBuilder(
            controller: _portal,
            overlayChildBuilder: _overlay,
            // A screen reader's tap on the open menu's anchor is no press
            // outside: the anchor toggles the menu itself.
            child: _back.inside(
              active: widget.open,
              _AnchorSemantics(
                expanded: widget.open,
                natives: _natives,
                child: CloudyMergedAdditions(
                  natives: _natives,
                  expanded: widget.open,
                  child: CloudyMenuAnchorKeys._(
                    takes: _anchorTakes,
                    child: widget.anchor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // The tap that opens the menu lands on the release; the open it asks for
  // builds in the next frame, so the mark holds until that frame is out.
  void _pointerEnded() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _pointerOnAnchor = false)
      ..scheduleFrame();
  }
}

/// The keys a menu's anchor takes, for an anchor control with key handling
/// of its own: the menu's handler sits above the control's, so the control
/// asks [takes] and leaves those keys to bubble up. Internal.
class CloudyMenuAnchorKeys extends InheritedWidget {
  /// Constructs the marker.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenuAnchorKeys._({required this.takes, required super.child});

  /// Whether this marker's menu takes [key] from its anchor now.
  final bool Function(LogicalKeyboardKey key) takes;

  /// Whether any menu around [context] takes [key] from its anchor now. Every
  /// enclosing menu is asked: an inner menu that leaves a key lets it bubble
  /// to an outer one (an open outer menu's Home under a closed inner one).
  /// Read at the key press, so it registers no dependency.
  static bool menuTakes(BuildContext context, LogicalKeyboardKey key) {
    var taken = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is CloudyMenuAnchorKeys && widget.takes(key)) taken = true;
      return !taken;
    });
    return taken;
  }

  @override
  bool updateShouldNotify(CloudyMenuAnchorKeys oldWidget) => false;
}

/// One semantics node for the anchor: its own label, role and actions, with
/// the menu's state as its expanded flag (the web's `aria-expanded`, set on
/// the open and on the close). A native anchor is its own node, the state
/// its expanded status.
class _AnchorSemantics extends SingleChildRenderObjectWidget {
  /// Constructs the node.
  // ignore: unnecessary_type_name_in_constructor
  const _AnchorSemantics({
    required this.expanded,
    required this.natives,
    required Widget super.child,
  });

  final bool expanded;
  final CloudyNativeChildren natives;

  @override
  _RenderAnchorSemantics createRenderObject(BuildContext context) =>
      _RenderAnchorSemantics(expanded: expanded)..natives = natives;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAnchorSemantics renderObject,
  ) {
    renderObject
      ..expanded = expanded
      ..natives = natives;
  }
}

class _RenderAnchorSemantics extends RenderCloudyMergedControl {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderAnchorSemantics({required this._expanded});

  bool _expanded;
  bool get expanded => _expanded;
  set expanded(bool value) {
    if (value == _expanded) return;
    _expanded = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (mergesControl) config.isExpanded = _expanded;
  }

  @override
  List<DiagnosticsNode> describeExtraControls(int controls) => [
    ErrorSummary('CloudyMenu takes exactly one anchor control.'),
    ErrorDescription(
      'Its anchor holds $controls controls, which would merge into one node '
      'under one expanded state.',
    ),
    ErrorHint(
      'Pass one control as the anchor; put any others beside the menu.',
    ),
  ];
}

/// Hangs the panel 4px under the anchor on its start edge, or 4px over it
/// when the window has no room below and has room above; at least 180 wide,
/// kept 8px inside the window's sides.
class _MenuLayout extends SingleChildLayoutDelegate {
  /// Constructs the layout.
  // ignore: unnecessary_type_name_in_constructor
  const _MenuLayout({
    required this.trigger,
    required this.rtl,
    required this.onFlip,
  });

  static const double _gap = CloudySpace.s1;
  static const double _minWidth = 180;
  static const double _inset = 8;

  final Rect trigger;
  final bool rtl;
  final ValueChanged<bool> onFlip;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: _minWidth,
        maxWidth: math.max(_minWidth, constraints.maxWidth - 2 * _inset),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = trigger.bottom + _gap;
    final up =
        below + childSize.height > size.height &&
        trigger.top - _gap - childSize.height >= 0;
    onFlip(up);
    final top = up ? trigger.top - _gap - childSize.height : below;
    final start = rtl ? trigger.right - childSize.width : trigger.left;
    final left = math.max(
      _inset,
      math.min(start, size.width - _inset - childSize.width),
    );
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      oldDelegate.trigger != trigger || oldDelegate.rtl != rtl;
}

/// One row on [CloudyPress], no squash: the web's press block does not name
/// `.menu-item`. A checkbox row toggles in place and is a menu item checkbox.
class _Row extends StatelessWidget {
  /// Constructs a row.
  // ignore: unnecessary_type_name_in_constructor
  const _Row({required this.item, required this.scope});

  final CloudyMenuItem item;
  final _RowScope scope;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final enabled = item._acts;
    final checked = item.checked;
    // 40 tall on a phone, under the 44 floor: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyPress(
        key: ValueKey('cloudyMenuRow:${item.label}'),
        onPressed: !enabled
            ? null
            : checked == null
            ? () => scope.menu._activate(item)
            : () => scope.menu._toggle(context, item, scope.node),
        focusNode: scope.node,
        semanticLabel: item.label,
        squash: false,
        button: false,
        role: checked == null
            ? SemanticsRole.menuItem
            : SemanticsRole.menuItemCheckbox,
        checked: checked,
        builder:
            (context, {required hovered, required pressed, required focused}) {
              // The band follows hover and focus in the traditional highlight
              // mode (the ring's `focused`: keys, or a mouse click); a touched
              // row keeps focus for the arrows without the band, where the
              // web's `.focus` class follows every focusin on a row (ui.js).
              final lit = enabled && (hovered || focused);
              final Color? fill;
              final Color label;
              if (!enabled) {
                fill = null;
                label = p.textDisabled;
              } else if (item.danger) {
                fill = lit
                    ? CloudyMix.tint(p.danger, 0.10, p.tintGround, p)
                    : null;
                label = lit ? p.dangerText : p.danger;
              } else {
                fill = lit ? p.surface2 : null;
                label = lit ? p.text : p.text2;
              }
              return cloudyFocusRing(
                focused: focused,
                accent: p.accent,
                radius: CloudyRadii.r1,
                corners: scope.corners,
                // `.popover-menu .menu-item:focus-visible { outline-offset:
                // -2px; box-shadow: none }`: inside the row, no keyline.
                offset: -2,
                child: CloudyMenuRowFace(
                  label: item.label,
                  icon: item.icon,
                  fill: fill,
                  color: label,
                  corners: scope.corners,
                  box: checked == null
                      ? null
                      : _RowBox(
                          checked: checked,
                          enabled: enabled,
                          label: item.label,
                        ),
                ),
              );
            },
      ),
    );
  }
}

/// A checkbox row's box: the checkbox family's own, as the web's row holds
/// the system's checkbox input. The row stays the one target, focus stop
/// and node (the web's input is `aria-hidden` and out of the Tab order).
class _RowBox extends StatelessWidget {
  /// Constructs the box.
  // ignore: unnecessary_type_name_in_constructor
  const _RowBox({
    required this.checked,
    required this.enabled,
    required this.label,
  });

  final bool checked;
  final bool enabled;
  final String label;

  // The row acts; the box only wears the row's enabled state.
  static void _rowActs(bool _) {}

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // The row's press already keeps its face out of the semantics tree.
    child: ExcludeFocus(
      child: CloudyCheckbox(
        value: checked,
        onChanged: enabled ? _rowActs : null,
        semanticLabel: label,
      ),
    ),
  );
}

/// A `.menu-item`'s face, the menu's rows and the select's options alike:
/// the band in [fill] (none when null), rounded at [corners], under the 14px
/// [label] and its optional 14px [icon] in [color], 8px of padding above and
/// below and [inline] beside, 40 tall on a coarse pointer, its colours easing
/// on the tint clock. A checkbox row's [box] leads, and the row gives 2px of
/// its block padding back (`.filter-menu .menu-item`). Internal.
class CloudyMenuRowFace extends StatelessWidget {
  /// Constructs a row's face.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMenuRowFace({
    required this.label,
    required this.fill,
    required this.color,
    super.key,
    this.icon,
    this.inline = 10,
    this.box,
    this.corners = CloudyRadii.all,
  });

  /// The row's label.
  final String label;

  /// The band behind the row; null paints none.
  final Color? fill;

  /// The label's and the glyph's colour.
  final Color color;

  /// The leading glyph.
  final CloudyIcons? icon;

  /// The padding beside the label: the menu's 10, a select's 7 (beside the
  /// panel's 1px edge and 4px gutter).
  final double inline;

  /// A checkbox row's box, before the glyph; null for any other row.
  final Widget? box;

  /// The band's corners: --r-1, or the panel's less its gutter on a side
  /// that meets the panel's corners.
  final BorderRadius corners;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final platform = Theme.of(context).platform;
    final coarse =
        platform == TargetPlatform.iOS || platform == TargetPlatform.android;
    final icon = this.icon;
    final box = this.box;
    // `.menu-item`'s background transition: no reduced-motion block names
    // it, so it runs under reduced motion too.
    return AnimatedContainerPreserved(
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      // `.menu-item { min-height: var(--space-10) }` on touch.
      constraints: BoxConstraints(minHeight: coarse ? CloudySpace.s10 : 0),
      padding: EdgeInsets.symmetric(
        vertical: box == null ? 8 : 6,
        horizontal: inline,
      ),
      decoration: BoxDecoration(color: fill, borderRadius: corners),
      // `.menu-item`'s `color` transition, the glyph's `currentColor` on the
      // same one.
      child: TweenAnimationBuilderPreserved<Color?>(
        tween: ColorTween(end: color),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        builder: (context, tint, _) => Row(
          spacing: CloudySpace.s3,
          children: [
            ?box,
            if (icon != null)
              IconTheme(
                data: IconThemeData(color: tint ?? color),
                child: CloudyIcon(icon, size: CloudyIconSize.sm),
              ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.scaled(
                  CloudyType.base,
                  scaler,
                ).copyWith(color: tint ?? color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
