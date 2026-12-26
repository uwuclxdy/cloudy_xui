// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu: what was touched turns into a short list of things to do, and
// back (grown.dart). A tap opens it, or one finger does all of it: down on the
// anchor, along to a row, up (slide_pick.dart). The open state is the app's.
// On iOS 26+ it is Apple's own menu instead (native_menu.dart).
//
// A finger leaves focus where it is, so a text field keeps its keyboard. With
// keys the anchor is the one Tab stop and the rows take focus by script only:
// Enter, Space or ArrowDown on the anchor open the menu on the first row,
// ArrowUp on the last, and in a menu a finger has opened the first ArrowDown,
// ArrowUp, Home or End moves focus in (an anchor with keys of its own, the
// segmented control, keeps every other key). In the rows the arrows walk and
// wrap past the cuts and the rows that are off, Home and End land on the ends,
// Enter and Space fire the row and close (a checkbox row toggles and keeps the
// menu open, focus on itself), Escape closes and gives focus back to the
// anchor, Tab closes and moves on from it. A press outside closes it, and so
// does Android's back, ahead of the page under it (panel_back.dart).
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/entry.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/native_menu.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A menu that grows out of its anchor and closes back into it; on iOS 26+,
/// Apple's own menu, with the same rows.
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
/// It covers the [anchor] and reaches to where there is room, the page dimmed
/// under it; a tap beside it only closes it. A menu opened by a finger leaves
/// focus where it is, so a text field keeps its keyboard. For a menu whose
/// open state the app has no use for, `showCloudyMenu` is one call.
///
/// The [anchor] toggles [open] through the app; the menu asks the app to open
/// it from ArrowDown or ArrowUp, on a `CloudySegmented` anchor too, and from a
/// finger that rests on the anchor or sets out from it toward the menu: the
/// same finger then picks the row it lets go on, and leaves the menu open when
/// it lets go beside them. An anchor that is off opens nothing. It asks the app
/// to close it from a row, Escape, Tab or a press outside. On Android, back
/// (the button, or a committed back gesture) with the menu open asks the app to
/// close it as a press outside does, and leaves the page under it. A screen
/// reader's action on a control outside the menu and its anchor is a press
/// outside too, and its close runs after the control's own handler, so a merged
/// anchor's toggle stays shut: a control outside the menu whose handler opens
/// it leaves it closed. A pop sent from a row, a checkbox row's toggle, a
/// screen reader's action on another control (after an await too), or a route
/// pushed over the page leaves the page; any other pop of the menu's route
/// while it is open (a timer's, a stream's, a checkbox row's toggle's after an
/// await) closes the menu the same way instead. A [PopScope] or `WillPopScope`
/// vetoing that route's pop hears back first, and the menu stays open. While it
/// is open, `Navigator.canPop` reads true on a first route. A menu mounted
/// above the app's [Navigator], or kept open by the app after asking to close,
/// leaves back to the navigator.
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
  /// A menu of [items] on [anchor].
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
  /// own (every package control does) fails in debug while semantics is built
  /// (every widget test, and any run with a screen reader on). The check counts
  /// semantics nodes that are controls, a custom action alone making one, so it
  /// does not see a control that builds no node of its own, a `ListTile`'s tap
  /// around its `Switch` being the common case, or a node that only scrolls or
  /// dismisses.
  final Widget anchor;

  /// The rows: [CloudyMenuItem]s and [CloudyMenuDivider]s.
  final List<CloudyMenuEntry> items;

  /// What a screen reader calls the open menu; null names none. The drawn
  /// menu's only: Apple's menu on iOS 26+ is sent none.
  final String? semanticLabel;

  @override
  State<CloudyMenu> createState() => _CloudyMenuState();
}

/// One entry of a [CloudyMenu]'s items: a [CloudyMenuItem] or a
/// [CloudyMenuDivider], and nothing else, so every menu can go to Apple's
/// own as data.
sealed class CloudyMenuEntry extends StatelessWidget {
  /// Constructs an entry.
  const CloudyMenuEntry({super.key});
}

/// One row of a [CloudyMenu].
class CloudyMenuItem extends CloudyMenuEntry {
  /// A row named [label].
  const CloudyMenuItem({
    required this.label,
    super.key,
    this.onPressed,
    this.note,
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

  /// What the row does, under its label. Apple's menu on iOS 26+ shows none.
  final String? note;

  /// Runs the row's action; the menu closes first. Null makes the row inert:
  /// no hover, no focus, no action. A checkbox row takes [onToggled]
  /// instead.
  final VoidCallback? onPressed;

  /// Non-null makes the row a checkbox: the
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
  final bool? checked;

  /// Hears a checkbox row's new state. Null makes the row inert: no hover,
  /// no focus, no toggle.
  final ValueChanged<bool>? onToggled;

  /// Whether the row does anything now. Internal.
  @internal
  bool get acts => checked == null ? onPressed != null : onToggled != null;

  /// The drawing before the label. In a menu where some rows have one, the
  /// labels of all stand under each other.
  final CloudyIcons? icon;

  /// Whether what the row does cannot be undone.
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

/// The cut between two runs of rows.
class CloudyMenuDivider extends CloudyMenuEntry {
  /// Constructs a divider.
  const CloudyMenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: CloudySpace.nested / 2),
    child: SizedBox(
      height: CloudySpace.cut,
      child: ColoredBox(color: CloudyTokens.of(context).palette.bg),
    ),
  );
}

/// What stands before the labels of a menu's rows: a box to tick, a drawing.
/// Every row keeps the room of both, or the labels would stagger.
typedef _Before = ({bool box, bool drawing});

_Before _beforeOf(List<CloudyMenuEntry> entries) {
  final rows = entries.whereType<CloudyMenuItem>();
  return (
    box: rows.any((row) => row.checked != null),
    drawing: rows.any((row) => row.icon != null),
  );
}

class _RowScope extends InheritedWidget {
  const _RowScope({
    required this.before,
    required this.pick,
    required super.child,
    this.toggle,
    this.node,
    this.autofocus = false,
  });

  final _Before before;

  /// Closes the menu and runs the row.
  final void Function(CloudyMenuItem item) pick;

  /// Toggles a checkbox row.
  final void Function(BuildContext row, CloudyMenuItem item)? toggle;

  final FocusNode? node;
  final bool autofocus;

  // The two closures read the menu's state live.
  @override
  bool updateShouldNotify(_RowScope oldWidget) =>
      oldWidget.node != node ||
      oldWidget.autofocus != autofocus ||
      oldWidget.before != before;
}

/// How many entries of earlier rows the open Apple's menu of [state] keeps
/// for reading a late pick. Internal.
@visibleForTesting
int debugCloudyMenuHistory(State<CloudyMenu> state) =>
    (state as _CloudyMenuState)._apple.history;

class _CloudyMenuState extends State<CloudyMenu>
    with TickerProviderStateMixin
    implements CloudyAppleMenuHost {
  late final CloudyAppleMenu _apple = CloudyAppleMenu(this);
  late final CloudyPanelGrowth _growth = CloudyPanelGrowth(
    vsync: this,
    onGone: _onGone,
  );
  late final CloudyPanelBack _back = CloudyPanelBack(_closeOutside);
  OverlayPortalController _portal = OverlayPortalController();

  final FocusNode _wrapper = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
    debugLabel: 'CloudyMenu',
  );
  // One for each row, in the order of the rows.
  final List<FocusNode> _rows = [];
  // A native anchor (iOS 26+) takes the open state as its own.
  final CloudyNativeChildren _natives = CloudyNativeChildren();

  // On its way out: the app has let go of it and the panel is still seen.
  bool _closing = false;
  // The app has been asked to close it and has not answered.
  bool _asked = false;
  bool _begun = false;
  bool _pointerOnAnchor = false;
  // The row an arrow key asked the next open to focus: 0 the first, -1 the
  // last.
  int? _aim;
  // Heard only while ours is drawn on iOS, where the probe may still answer.
  CloudyGlassSupport? _support;

  @override
  List<CloudyMenuEntry> get entries => widget.items;

  List<CloudyMenuItem> get _items =>
      widget.items.whereType<CloudyMenuItem>().toList();

  bool get _openNow => widget.open && !_closing;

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
    if (_begun) return;
    _begun = true;
    if (widget.open) _show(focus: false);
  }

  @override
  void didUpdateWidget(CloudyMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRows();
    if (widget.open == oldWidget.open) {
      if (!widget.open) return;
      if (_apple.reopens && cloudyNativeApple()) {
        _show(focus: false);
      } else {
        _apple.update();
      }
    } else if (widget.open) {
      _show(focus: true);
    } else {
      _apple.dismiss();
      _hide();
    }
  }

  @override
  void deactivate() {
    _growth.deactivate();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _growth.activate();
  }

  @override
  void dispose() {
    _back.release();
    _unlisten();
    _apple.dispose();
    _growth.dispose();
    _wrapper.dispose();
    _natives.dispose();
    for (final node in _rows) {
      node.dispose();
    }
    super.dispose();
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

  // The probe answers after a menu drew ours (the app's first frame waits on
  // it, up to its limit): the panel goes at once, closing or not, and an open
  // one hands the open to Apple's menu.
  void _onSupport() {
    if (!_portal.isShowing || !cloudyNativeApple()) return;
    _unlisten();
    if (_focusInRows) _anchorNode?.requestFocus();
    _growth.cut();
    _portal.hide();
    final open = _openNow;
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

  void _show({required bool focus}) {
    _asked = false;
    final aim = _aim;
    _aim = null;
    // Apple's menu moves its own focus.
    if (cloudyNativeApple()) return unawaited(_apple.present());
    _closing = false;
    _listen();
    if (!_portal.isShowing) _portal = OverlayPortalController()..show();
    _back.hold(context);
    _growth.open(context);
    // A pointer leaves focus where it is; every other open moves it into the
    // rows, on the one an arrow asked for or the first.
    final row = aim ?? (focus && !_pointerOnAnchor && !cloudyTyping ? 0 : null);
    if (row == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open) _focusRow(row);
    });
  }

  void _hide() {
    if (!_portal.isShowing || _closing) return;
    _closing = true;
    _back.release();
    _growth.close(context);
    // Focus never stays on a row that is about to go.
    if (_focusInRows) _anchorNode?.requestFocus();
  }

  void _onGone() {
    if (!mounted) return;
    if (_portal.isShowing) _portal.hide();
    _unlisten();
    setState(() => _closing = false);
  }

  void _askOpen() {
    if (!_openNow) widget.onOpenChanged(true);
  }

  @override
  void askClose() {
    if (!_openNow || _asked) return;
    _asked = true;
    // Back is the navigator's again before a row's action runs, so a pop it
    // sends reaches the page.
    _back.release();
    widget.onOpenChanged(false);
  }

  void _closeToAnchor() {
    askClose();
    if (!cloudyTyping) _anchorNode?.requestFocus();
  }

  // A press outside, and Android back.
  void _closeOutside() {
    if (!_openNow) return;
    final inRows = _focusInRows;
    askClose();
    if (inRows) _anchorNode?.requestFocus();
  }

  // A screen reader's tap or long press reaches the tap region too, as a
  // press at its node's centre, before the node's own handler runs: an
  // anchor an app merges into a larger node would toggle the menu open again
  // right after this close. The close runs once the event's handlers have; a
  // pointer's tap lands on a later event, so it sees no difference.
  void _onOutside(PointerDownEvent event) => scheduleMicrotask(() {
    // The second tap of a double tap on the anchor lands beside the menu.
    if (!mounted || !_growth.arrived) return;
    cloudyRunAppCallback(
      'while closing the menu on a press outside it',
      _closeOutside,
    );
  });

  @override
  void pick(CloudyMenuItem item) {
    final action = item.onPressed;
    if (action == null) return;
    _closeToAnchor();
    action();
  }

  // A checkbox row toggles in place: the menu stays open, and focus lands on
  // the row a pointer toggled, unless a text field would lose its keyboard.
  void _toggle(BuildContext row, CloudyMenuItem item, FocusNode node) {
    final (checked, run) = (item.checked, item.onToggled);
    if (checked == null || run == null) return;
    cloudySelectionTick(row);
    if (!cloudyTyping) node.requestFocus();
    // The menu stays open, but a pop the toggle sends reaches the page.
    _back.letGo();
    run(!checked);
  }

  /// The indices of the rows that act.
  List<int> get _enabled => [
    for (final (i, item) in _items.indexed)
      if (item.acts) i,
  ];

  int get _focusedRow => _rows.indexWhere((node) => node.hasFocus);

  bool get _focusInRows => _focusedRow >= 0;

  /// The anchor's own focus node: the focusable node under the menu that is
  /// a Tab stop (the rows never are).
  FocusNode? get _anchorNode => _wrapper.descendants
      .where((node) => node.canRequestFocus && !node.skipTraversal)
      .firstOrNull;

  /// Focuses the row [index] counts to among those that act, wrapping: 0 the
  /// first, -1 the last.
  void _focusRow(int index) {
    final enabled = _enabled;
    // Apple's menu has no rows here to focus.
    if (enabled.isEmpty || !_portal.isShowing) return;
    _rows[enabled[index % enabled.length]].requestFocus();
  }

  /// Moves focus [step] rows on from the focused one, wrapping.
  void _walk(int step) {
    final from = _enabled.indexOf(_focusedRow);
    _focusRow(from < 0 ? (step > 0 ? 0 : -1) : from + step);
  }

  // The keys the anchor takes while focus is on it, before an anchor control
  // that has keys of its own (CloudyMenuAnchorKeys) acts on them.
  bool _anchorTakes(LogicalKeyboardKey key) {
    if (_focusInRows) return false;
    return switch (key) {
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowUp => true,
      LogicalKeyboardKey.home ||
      LogicalKeyboardKey.end ||
      LogicalKeyboardKey.escape => _openNow,
      _ => false,
    };
  }

  // Focus is on the anchor: the closed keys open, an open menu takes focus
  // into its rows.
  KeyEventResult _onAnchorKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (!_anchorTakes(key)) {
      // Tab closes and lets focus move on as it would.
      if (!_focusInRows && _openNow && key == LogicalKeyboardKey.tab) {
        askClose();
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.escape) {
      askClose();
      return KeyEventResult.handled;
    }
    final row =
        key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.home
        ? 0
        : -1;
    if (_openNow) {
      _focusRow(row);
    } else {
      _aim = row;
      _askOpen();
    }
    return KeyEventResult.handled;
  }

  // Focus is on a row: Enter and Space are the row's own (CloudyPress).
  KeyEventResult _onMenuKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final pressed = event is KeyDownEvent;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _walk(1);
      case LogicalKeyboardKey.arrowUp:
        _walk(-1);
      case LogicalKeyboardKey.home:
        _focusRow(0);
      case LogicalKeyboardKey.end:
        _focusRow(-1);
      case LogicalKeyboardKey.escape:
        if (pressed) _closeToAnchor();
      case LogicalKeyboardKey.tab:
        if (pressed) _tabOn();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // Tab goes on from the anchor, once it holds focus again.
  void _tabOn() {
    final back = HardwareKeyboard.instance.isShiftPressed;
    final anchor = _anchorNode;
    _closeToAnchor();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (anchor == null || !anchor.hasFocus) return;
      if (back) {
        anchor.previousFocus();
      } else {
        anchor.nextFocus();
      }
    });
  }

  // The tap that opens the menu lands on the release; the open it asks for
  // builds in the next frame, so the mark holds until that frame is out.
  void _pointerEnded() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _pointerOnAnchor = false)
      ..scheduleFrame();
  }

  Widget _overlay(BuildContext context) {
    final before = _beforeOf(widget.items);
    var row = 0;
    return CloudyGrownPanel(
      growth: _growth,
      least: _least,
      // A tap on the menu while it closes.
      onReopen: _askOpen,
      child: _back.inside(
        TapRegion(
          groupId: this,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onMenuKey,
            child: _Rows(
              label: widget.semanticLabel,
              children: [
                for (final entry in widget.items)
                  switch (entry) {
                    CloudyMenuItem() => _scoped(before, entry, _rows[row++]),
                    CloudyMenuDivider() => entry,
                  },
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Two short words would make a menu a thumb hides.
  static const double _least = 160;

  Widget _scoped(_Before before, CloudyMenuItem item, FocusNode node) =>
      _RowScope(
        before: before,
        node: node,
        pick: pick,
        toggle: (row, item) => _toggle(row, item, node),
        child: item,
      );

  @override
  Widget build(BuildContext context) => Focus(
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
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: _overlay,
          // A screen reader's tap on the open menu's anchor is no press
          // outside: the anchor toggles the menu itself.
          child: _back.inside(
            active: widget.open,
            CloudySlideOpener(
              slide: _growth.slide,
              // Apple's menu opens by its own touches.
              onOpen: _openNow || cloudyNativeApple() ? null : _askOpen,
              child: CloudyPanelAnchor(
                growth: _growth,
                child: _AnchorSemantics(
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
      ),
    ),
  );
}

/// The keys a menu's anchor takes, for an anchor control with key handling
/// of its own: the menu's handler sits above the control's, so the control
/// asks [takes] and leaves those keys to bubble up. Internal.
class CloudyMenuAnchorKeys extends InheritedWidget {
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
/// the menu's state as its expanded flag. A native anchor is its own node, the
/// state its expanded status.
class _AnchorSemantics extends SingleChildRenderObjectWidget {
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
  ) => renderObject
    ..expanded = expanded
    ..natives = natives;
}

class _RenderAnchorSemantics extends RenderCloudyMergedControl {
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

/// The rows under each other, in the gutter a panel keeps round them.
class _Rows extends StatelessWidget {
  const _Rows({required this.label, required this.children});

  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('cloudyMenuPanel'),
    role: SemanticsRole.menu,
    label: label,
    explicitChildNodes: true,
    child: CloudyScrollFade(
      axis: Axis.vertical,
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.all(CloudySpace.nested),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// One row. A checkbox row toggles in place and is a menu item checkbox.
class _Row extends StatefulWidget {
  const _Row({required this.item, required this.scope});

  final CloudyMenuItem item;
  final _RowScope scope;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  // The finger that opened the menu is on it.
  bool _over = false;

  void _onOver(bool over) {
    if (over) cloudySelectionTick(context);
    setState(() => _over = over);
  }

  void _press() {
    final _Row(:item, :scope) = widget;
    item.checked == null ? scope.pick(item) : scope.toggle!(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final _Row(:item, :scope) = widget;
    final checked = item.checked;
    final press = item.acts ? _press : null;
    return CloudySlideRow(
      onOver: _onOver,
      onPick: press,
      child: CloudyEntry(
        rowKey: ValueKey('cloudyMenuRow:${item.label}'),
        label: item.label,
        note: item.note,
        danger: item.danger,
        held: _over,
        onPressed: press,
        focusNode: scope.node,
        autofocus: scope.autofocus,
        button: false,
        role: checked == null
            ? SemanticsRole.menuItem
            : SemanticsRole.menuItemCheckbox,
        checked: checked,
        leading: scope.before.box || scope.before.drawing
            ? _Leading(before: scope.before, item: item)
            : null,
      ),
    );
  }
}

/// What stands before a row's label, in the room every row has for it.
class _Leading extends StatelessWidget {
  const _Leading({required this.before, required this.item});

  final _Before before;
  final CloudyMenuItem item;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: CloudySpace.inset,
    children: [
      if (before.box)
        SizedBox.square(
          dimension: CloudyEntry.drawing,
          child: item.checked == null ? null : Center(child: _Box(item)),
        ),
      if (before.drawing)
        SizedBox.square(
          dimension: CloudyEntry.drawing,
          child: switch (item.icon) {
            null => null,
            final icon => CloudyIcon(icon),
          },
        ),
    ],
  );
}

/// A checkbox row's box: the checkbox family's own. The row stays the one
/// target, focus stop and node.
class _Box extends StatelessWidget {
  const _Box(this.item);

  final CloudyMenuItem item;

  // The row acts; the box only wears its state.
  static void _rowActs(bool _) {}

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // The row's press already keeps its face out of the semantics tree.
    child: ExcludeFocus(
      child: CloudyCheckbox(
        value: item.checked,
        onChanged: item.acts ? _rowActs : null,
        semanticLabel: item.label,
      ),
    ),
  );
}

/// Opens a menu of [items] out of the button carrying the id [from]
/// (`CloudyPressable.id`), for a button that needs no open state of its own.
///
/// ```dart
/// CloudyPressable(
///   id: 'attach',
///   semanticLabel: 'Attach',
///   onPressed: () => showCloudyMenu(
///     context: context,
///     from: 'attach',
///     semanticLabel: 'Attach',
///     items: [
///       CloudyMenuItem(label: 'Files', onPressed: pickFiles),
///       CloudyMenuItem(label: 'Photos', onPressed: pickPhotos),
///     ],
///   ),
///   groundInset: const EdgeInsets.all(CloudySpace.loose),
///   child: const SizedBox.square(
///     dimension: CloudyControls.hit,
///     child: Center(child: CloudyIcon(CloudyIcons.plus)),
///   ),
/// )
/// ```
///
/// It closes on a row, a tap beside it, Escape and back, and the future ends
/// once it is asked to; a row's action runs after the close, so a pop it sends
/// leaves the page. A text field keeps its keyboard under a menu a finger
/// opened. On iOS 26+ it is Apple's own menu.
///
/// The items are the ones given here for as long as it is open; a menu whose
/// rows change while it is up, or with checkbox rows, is a [CloudyMenu]. One
/// of several with what each means is a `CloudyChoices` in a
/// `CloudyPanelRoute`.
Future<void> showCloudyMenu({
  required BuildContext context,
  required Object from,
  required String semanticLabel,
  required List<CloudyMenuEntry> items,
}) {
  assert(
    items.every((e) => e is! CloudyMenuItem || e.checked == null),
    'showCloudyMenu: a checkbox row changes while the menu is up; use '
    'CloudyMenu',
  );
  if (cloudyNativeApple()) return _showApple(context, from, items);
  // Under a finger focus stays where it is: a text field keeps its keyboard.
  final keys =
      cloudyKeyFiring ||
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
  final first = keys
      ? items.indexWhere((e) => e is CloudyMenuItem && e.acts)
      : -1;
  final before = _beforeOf(items);
  return Navigator.push(
    context,
    CloudyPanelRoute<void>(
      from: from,
      semanticLabel: semanticLabel,
      builder: (context) => Semantics(
        role: SemanticsRole.menu,
        explicitChildNodes: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _CloudyMenuState._least - 2 * CloudySpace.nested,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in items.indexed)
                if (item is CloudyMenuItem)
                  _RowScope(
                    before: before,
                    autofocus: i == first,
                    pick: (item) {
                      Navigator.pop(context);
                      item.onPressed?.call();
                    },
                    child: item,
                  )
                else
                  item,
            ],
          ),
        ),
      ),
    ),
  );
}

// Apple's menu needs only a place to hang from, so one of ours stands open at
// the button's for as long as Apple's is up.
Future<void> _showApple(
  BuildContext context,
  Object from,
  List<CloudyMenuEntry> items,
) {
  Rect? at;
  void look(Element element) {
    if (at != null) return;
    if (element case StatefulElement(:final CloudyOpener state)
        when state.id == from) {
      final box = state.box;
      if (box != null && box.hasSize) {
        at = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
      }
      return;
    }
    element.visitChildren(look);
  }

  final overlay = Overlay.of(context);
  overlay.context.visitChildElements(look);
  final origin = (overlay.context.findRenderObject()! as RenderBox)
      .localToGlobal(Offset.zero);
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned.fromRect(
      rect: (at ?? Rect.zero).shift(-origin),
      child: IgnorePointer(
        child: CloudyMenu(
          open: true,
          onOpenChanged: (_) {
            if (done.isCompleted) return;
            done.complete();
            entry
              ..remove()
              ..dispose();
          },
          anchor: const SizedBox.expand(),
          items: items,
        ),
      ),
    ),
  );
  overlay.insert(entry);
  return done.future;
}
