// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The menu: what was touched turns into a short list of things to do, and back
// (grown.dart). A tap opens it, or one finger does all of it: down on the
// anchor, along to a row, up (slide_pick.dart). An app gives the rows to the
// part that opens them, and CloudyPartMenu holds the open state for each of
// those. On iOS 26+ it is Apple's own menu instead (native_menu.dart).
//
// A finger leaves focus where it is, so a text field keeps its keyboard. With
// keys the anchor is the one Tab stop and the rows take focus by script only:
// Enter, Space or ArrowDown on the anchor open the menu on the first row,
// ArrowUp on the last, and in a menu a finger has opened the first ArrowDown,
// ArrowUp, Home or End moves focus in. In the rows the arrows walk and wrap
// past the cuts and the rows that are off, Home and End land on the ends, Enter
// and Space fire the row and close (a checkbox row toggles and keeps the menu
// open, focus on itself), Escape closes and gives focus back to the anchor, Tab
// closes and moves on from it. A press outside closes it, by a key on another
// part too, and so do Escape wherever focus is and Android's back, ahead of the
// page under it (panel_back.dart).
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/entry.dart';
import 'package:cloudy_xui/src/foot_fold.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart' show cloudyOutOfBuild;
import 'package:cloudy_xui/src/grown.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/native_menu.dart';
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpener, CloudyPanelRoute;
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/panel_rows.dart' show CloudyPanelRows;
import 'package:cloudy_xui/src/press.dart'
    show CloudyKeyVerdict, cloudyTakeReaderTap;
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/unavailable.dart' show CloudyUnavailableScope;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether a part has something to open: a [menu] with a row to show, or a
/// [panel] and no menu. Internal.
bool cloudyOpens(List<CloudyMenuEntry>? menu, WidgetBuilder? panel) =>
    menu?.any((entry) => entry is CloudyMenuItem) ?? panel != null;

/// A part that is pressed, and the menu or the panel it may have: keeps that
/// open or shut for the part, wherever the part has it from. Internal.
///
/// The part is built by [builder], and stays the same one as its menu comes and
/// goes: its focus, its press and whatever else it holds go along.
class CloudyPartMenu extends StatefulWidget {
  /// Gives the part of [builder] its [menu] or its [panel].
  const CloudyPartMenu({
    required this.menu,
    required this.panel,
    required this.onPressed,
    required this.semanticLabel,
    required this.builder,
    super.key,
    this.enabled = true,
    this.opener,
  });

  /// The rows; null for a part without a menu.
  final List<CloudyMenuEntry>? menu;

  /// What its panel holds; null for a part without one. A [menu] goes first.
  final WidgetBuilder? panel;

  /// What a press on a part with neither does.
  final VoidCallback? onPressed;

  /// What a screen reader calls the part, and so what it opens; null takes the
  /// words in the part.
  final String? semanticLabel;

  /// Whether the part can be pressed now. One in a `CloudyUnavailable` that
  /// cannot be used is off by itself.
  final bool enabled;

  /// The part itself, where it stands round this and not in it.
  final CloudyOpener? opener;

  /// Builds the part, given what a press on it does: null for a part that has
  /// nothing to do.
  final Widget Function(BuildContext context, VoidCallback? onPressed) builder;

  @override
  State<CloudyPartMenu> createState() => _CloudyPartMenuState();
}

class _CloudyPartMenuState extends State<CloudyPartMenu> {
  final GlobalKey _part = GlobalKey(debugLabel: 'CloudyPartMenu part');
  late final GlobalKey<_CloudyAnchoredMenuState> _menu = GlobalKey(
    debugLabel: 'CloudyPartMenu menu',
  );
  bool _open = false;

  // The rows it had last: a menu that closes because they are gone shows them
  // until it is shut. Null before it had something to open, and none in a part
  // with a panel.
  List<CloudyMenuEntry>? _rows;
  WidgetBuilder? _panel;
  String? _name;

  void _press() => _menu.currentState?._press();

  void _set(bool open) => setState(() {
    _open = open;
    if (open) _name = widget.semanticLabel ?? _words();
  });

  // What the part says by itself.
  String _words() {
    final said = <String>[];
    void look(Element element) {
      switch (element.widget) {
        case ExcludeSemantics(excluding: true):
          return;
        case Semantics(properties: SemanticsProperties(:final label?)):
          said.add(label);
          return;
        case RichText(:final text):
          said.add(text.toPlainText());
          return;
        case _:
          element.visitChildren(look);
      }
    }

    _part.currentContext?.visitChildElements(look);
    return said.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final CloudyPartMenu(:menu, :panel) = widget;
    final has = cloudyOpens(menu, panel);
    final live =
        has && widget.enabled && !CloudyUnavailableScope.holds(context);
    // A panel does not turn into a menu while it is open.
    if (!live || (menu == null) != (_panel != null)) _open = false;
    if (has) {
      _rows = menu ?? const [];
      _panel = menu == null ? panel : null;
    }
    final part = KeyedSubtree(
      key: _part,
      child: widget.builder(
        context,
        has
            ? _press
            : menu == null
            ? widget.onPressed
            : null,
      ),
    );
    final rows = _rows;
    if (rows == null) return part;
    return CloudyAnchoredMenu(
      key: _menu,
      open: _open,
      opens: live,
      expands: has,
      onOpenChanged: _set,
      semanticLabel: widget.semanticLabel ?? _name,
      words: _words,
      opener: widget.opener,
      items: rows,
      panel: _panel,
      anchor: part,
    );
  }
}

/// A menu that grows out of its anchor and closes back into it; on iOS 26+,
/// Apple's own menu, with the same rows. What opens it holds its open state:
/// [CloudyPartMenu] for every part an app builds. Internal.
///
/// With a [panel] in the place of [items] it is a [CloudyPanelRoute] instead,
/// which only a press opens, and which the app may pop as well. The rest of
/// this is about a menu.
///
/// It covers the [anchor] and reaches to where there is room, the page dimmed
/// under it; a tap beside it only closes it. A menu opened by a finger leaves
/// focus where it is, so a text field keeps its keyboard.
///
/// It asks to be opened from ArrowDown or ArrowUp, and from a finger that rests
/// on the anchor or sets out from it toward the menu: the same finger then
/// picks the row it lets go on, and leaves the menu open when it lets go beside
/// them. It asks to be closed from a row, Escape, Tab or a press outside. On
/// Android, back (the button, or a committed back gesture) closes it as a press
/// outside does, and leaves the page under it. Enter, Space or an arrow on a
/// focused part outside the menu and its anchor, and a screen reader's tap on
/// one, is a press outside too: a part of the package runs nothing on it.
/// Another part's handler that a screen reader's tap does run comes before the
/// close. Escape closes it wherever focus is. A pop sent from a row, a checkbox
/// row's toggle, or a route pushed over the page leaves the page; any other pop
/// of the menu's route while it is open (a timer's, a stream's, a checkbox
/// row's toggle's after an await) closes the menu the same way instead. A
/// [PopScope] or `WillPopScope` vetoing that route's pop hears back first, and
/// the menu stays open. While it is open, `Navigator.canPop` reads true on a
/// first route. A menu mounted above the app's [Navigator] leaves back to the
/// navigator.
class CloudyAnchoredMenu extends StatefulWidget {
  /// A menu of [items] on [anchor].
  const CloudyAnchoredMenu({
    required this.open,
    required this.onOpenChanged,
    required this.anchor,
    required this.items,
    super.key,
    this.panel,
    this.opens = true,
    this.expands = true,
    this.byFinger = false,
    this.semanticLabel,
    this.words,
    this.opener,
  });

  /// Whether the menu is open.
  final bool open;

  /// Asks for the menu to be opened or closed.
  final ValueChanged<bool> onOpenChanged;

  /// The control that opens the menu: exactly one, and the menu's one Tab
  /// stop. Its semantics node reads expanded while [open] holds. An anchor
  /// holding two controls that each build a semantics node of their own (every
  /// package control does) fails in debug while semantics is built (every
  /// widget test, and any run with a screen reader on). The check counts
  /// semantics nodes that are controls, a custom action alone making one, so it
  /// does not see a control that builds no node of its own, a `ListTile`'s tap
  /// around its `Switch` being the common case, or a node that only scrolls or
  /// dismisses.
  final Widget anchor;

  /// The rows: [CloudyMenuItem]s and [CloudyMenuDivider]s.
  final List<CloudyMenuEntry> items;

  /// What the panel holds that opens instead of a menu.
  final WidgetBuilder? panel;

  /// Whether the [anchor] opens it now.
  final bool opens;

  /// Whether a screen reader hears of the [anchor] that it is open or shut.
  final bool expands;

  /// Whether a finger has it opened from elsewhere than the [anchor]: focus
  /// then stays where it is, as under one on the anchor.
  final bool byFinger;

  /// What a screen reader calls the open menu; null names none. The drawn
  /// menu's only: Apple's menu on iOS 26+ is sent none.
  final String? semanticLabel;

  /// What the [anchor] says by itself, the name of a panel without a
  /// [semanticLabel].
  final ValueGetter<String>? words;

  /// See [CloudyPartMenu.opener].
  final CloudyOpener? opener;

  @override
  State<CloudyAnchoredMenu> createState() => _CloudyAnchoredMenuState();
}

/// One entry of a menu: a [CloudyMenuItem] or a [CloudyMenuDivider], and
/// nothing else, so every menu can go to Apple's own as data.
///
/// A menu is a list of these, given to whatever opens it as its `menu`: a
/// `CloudyButton`, a `CloudyPressable`, a `CloudyBlockRow.pressable`, a
/// `CloudyRow`, a `CloudyListRow` or a `CloudyBarItem`. Nothing else opens one.
///
/// ```dart
/// CloudyButton(
///   label: 'Actions',
///   menu: [
///     CloudyMenuItem(label: 'Rename', onPressed: rename),
///     const CloudyMenuDivider(),
///     CloudyMenuItem(label: 'Delete', danger: true, onPressed: delete),
///   ],
/// )
/// ```
///
/// The part does the rest. A tap, a click, Enter, Space, ArrowDown (focus on
/// the first row) and ArrowUp (on the last) open the menu; a finger that rests
/// on the part, or sets out from it toward the menu, opens it and picks the row
/// it lets go on. It grows out of the part and covers it, the page dimmed
/// under it. A row, a tap beside it, Escape, Tab, a second press and Android's
/// back close it; a row's action runs once the menu has let go of back, so a
/// pop it sends leaves the page. A menu that a finger opened leaves the
/// keyboard of a text field where it is.
///
/// The rows are the ones the part was built with last, while the menu is open
/// too: a checkbox row ([CloudyMenuItem.checked]) shows the app's state, and
/// rows come and go. A part whose list has no [CloudyMenuItem] is off.
///
/// On iOS 26+ it is Apple's own menu with the same rows, opened by a tap.
///
/// One of several, with what each means, is a `CloudySelect` or a
/// `CloudyChoices`. Something a row cannot hold, a slider, a field or a few
/// facts, goes into the part's `panel`: see `CloudyButton.panel`.
sealed class CloudyMenuEntry extends StatelessWidget {
  /// Constructs an entry.
  const CloudyMenuEntry({super.key});
}

/// One row of a menu.
///
/// A checkbox row ([checked]) toggles and keeps the menu open:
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

  /// The drawing before the label. Between dividers the labels line up. In a
  /// drawn menu a checkbox takes the drawing's place, ticked or not.
  final CloudyIcons? icon;

  /// Whether what the row does cannot be undone.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RowScope>();
    if (scope == null) {
      throw FlutterError(
        'CloudyMenuItem outside a menu.\n'
        'Pass it in the `menu` of what opens it, a CloudyButton or a '
        'CloudyRow.',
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

// Only rows in the same run share a column for a tick or drawing.
List<bool> _beforeOf(List<CloudyMenuEntry> entries) {
  final before = List.filled(entries.length, false);
  var start = 0;
  var marked = false;
  for (final (i, entry) in entries.indexed) {
    if (entry is CloudyMenuItem) {
      marked |= entry.checked != null || entry.icon != null;
    } else {
      if (marked) before.fillRange(start, i, true);
      start = i + 1;
      marked = false;
    }
  }
  if (marked) before.fillRange(start, entries.length, true);
  return before;
}

class _RowScope extends InheritedWidget {
  const _RowScope({
    required this.before,
    required this.spot,
    required this.node,
    required this.pick,
    required this.toggle,
    required super.child,
  });

  final bool before;
  final int spot;

  /// Closes the menu and runs the row.
  final void Function(CloudyMenuItem item) pick;

  /// Toggles a checkbox row.
  final ValueChanged<CloudyMenuItem> toggle;

  final FocusNode node;

  // The two closures read the menu's state live.
  @override
  bool updateShouldNotify(_RowScope oldWidget) =>
      oldWidget.spot != spot ||
      oldWidget.node != node ||
      oldWidget.before != before;
}

/// How many entries of earlier rows the open Apple's menu of [state] keeps
/// for reading a late pick. Internal.
@visibleForTesting
int debugCloudyMenuHistory(State<CloudyAnchoredMenu> state) =>
    (state as _CloudyAnchoredMenuState)._apple.history;

class _CloudyAnchoredMenuState extends State<CloudyAnchoredMenu>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin
    implements CloudyAppleMenuHost {
  // A list drops what it no longer shows, and the keyboard of a field in the
  // panel makes it show less: the panel would go with its part.
  @override
  bool get wantKeepAlive => _route != null;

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
    debugLabel: 'CloudyAnchoredMenu',
  );
  // One for each row, in the order of the rows.
  final List<FocusNode> _rows = [];
  // A native anchor (iOS 26+) takes the open state as its own.
  final CloudyNativeChildren _natives = CloudyNativeChildren();

  // On its way out: it is shut and the panel is still seen.
  bool _closing = false;
  // It has asked to be closed and is not yet.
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

  // The menus that are open, or were asked for in this frame. Two fingers on
  // two parts would open two.
  static final Set<_CloudyAnchoredMenuState> _up = {};

  // One left open under a page or a panel pushed over it holds up nothing
  // there, and counts again once that is gone; and none opens under one, by a
  // key on a part that kept focus.
  bool get _free => !_covered && _alone;

  bool get _alone =>
      _up.every((menu) => identical(menu, this) || menu._covered);

  // Whether its page is on its way out, or a page, a dialog or a panel lies
  // over it. A route of no such kind, a strip an app lays over a part of the
  // screen, covers nothing.
  bool get _covered => CloudyOpener.routesAround(context).any((route) {
    if (route.isCurrent) return false;
    if (!route.isActive) return true;
    Route<Object?>? top;
    route.navigator!.popUntil((at) {
      top = at;
      return true;
    });
    return top is ModalRoute<Object?> || _barred(route);
  });

  // Whether a page, a dialog or a panel lies over [route] with only strips on
  // top. Flutter names the topmost route alone, so it is told by the barrier it
  // lays under itself, which lets fingers through once it is on its way out.
  static bool _barred(ModalRoute<Object?> route) {
    final own = route.subtreeContext;
    final round = <Element>{};
    own?.visitAncestorElements((element) {
      round.add(element);
      return element.widget is! Overlay;
    });
    var over = false;
    var barred = false;
    // Every route lays its barrier under such an [IgnorePointer]; one that
    // lies in a strip, or is an app's own, stops no menu.
    void look(Element element, {bool lets = false}) {
      if (element == own) {
        over = true;
      } else if (over || round.contains(element)) {
        final widget = element.widget;
        barred |= over && lets && widget is ModalBarrier;
        final shut =
            widget is Overlay || widget is IgnorePointer && widget.ignoring;
        if (barred || over && shut) return;
        final goes = lets || over && widget is IgnorePointer;
        element.visitChildren((child) => look(child, lets: goes));
      }
    }

    if (round.isNotEmpty) look(round.last);
    return barred;
  }

  void _down() {
    if (!_up.remove(this)) return;
    _foot?.hold(this, on: false);
    FocusManager.instance.removeEarlyKeyEventHandler(_onKeyBeside);
    SemanticsBinding.instance.removeSemanticsActionListener(_onReaderBeside);
  }

  // Under an open menu of its own a page's foot stays as it is.
  CloudyFootFold? _foot;

  // While it is open a press on another part is one beside it, by a key or a
  // screen reader as by a finger: it shuts the menu and does nothing else.
  bool get _hearsBeside => switch (_route) {
    null => _portal.isShowing && _openNow && !_covered,
    // A menu that is open in it goes first.
    final panel => panel.isCurrent && _alone,
  };

  KeyEventResult _onKeyBeside(KeyEvent event) {
    if (event is! KeyDownEvent || !_hearsBeside || _wrapper.hasFocus) {
      return KeyEventResult.ignored;
    }
    final focus = FocusManager.instance.primaryFocus;
    // A panel has keys of its own.
    if (_route case final panel? when focus?.context?.mounted ?? false) {
      if (CloudyOpener.routesAround(focus!.context!).contains(panel)) {
        return KeyEventResult.ignored;
      }
    }
    final presses = switch (event.logicalKey) {
      LogicalKeyboardKey.escape => true,
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.numpadEnter ||
      LogicalKeyboardKey.space ||
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowRight =>
        // What is typed is the field's.
        focus != null && focus is! FocusScopeNode && !cloudyTyping,
      _ => false,
    };
    if (!presses) return KeyEventResult.ignored;
    _closeOutside();
    return CloudyKeyVerdict.swallow.apply(event, null);
  }

  void _onReaderBeside(SemanticsActionEvent event) {
    // Behind a panel there is nothing for one to tap.
    if (event.type != SemanticsAction.tap ||
        _route != null ||
        !_hearsBeside ||
        !_back.outside(event)) {
      return;
    }
    cloudyTakeReaderTap();
    scheduleMicrotask(() {
      if (mounted) _closeOutside();
    });
  }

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
  void didUpdateWidget(CloudyAnchoredMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRows();
    if (!widget.open) _down();
    if (_route case final panel?) {
      cloudyOutOfBuild(() => widget.open ? _showPanel() : _drop(panel));
    } else if (widget.open == oldWidget.open) {
      if (widget.open && widget.panel == null) _apple.update();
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
    _down();
    if (_route case final panel?) {
      _route = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _drop(panel));
    }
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

  void _rise() {
    _down();
    _up.add(this);
    _foot = CloudyFootScope.of(context)?.fold?..hold(this, on: true);
    FocusManager.instance.addEarlyKeyEventHandler(_onKeyBeside);
    SemanticsBinding.instance.addSemanticsActionListener(_onReaderBeside);
  }

  void _show({required bool focus}) {
    _rise();
    _asked = false;
    final aim = _aim;
    _aim = null;
    if (widget.panel != null) {
      final takesFocus = focus && !widget.byFinger;
      return cloudyOutOfBuild(() {
        if (mounted && widget.open) _showPanel(takesFocus: takesFocus);
      });
    }
    // Apple's menu moves its own focus.
    if (cloudyNativeApple()) return unawaited(_apple.present());
    _closing = false;
    _listen();
    if (!_portal.isShowing) _portal = OverlayPortalController()..show();
    _back.hold(context);
    _growth.open(context);
    // A pointer leaves focus where it is; every other open moves it into the
    // rows, on the one an arrow asked for or the first.
    final byFinger = _pointerOnAnchor || widget.byFinger;
    final row = aim ?? (focus && !byFinger && !cloudyTyping ? 0 : null);
    if (row == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open) _focusRow(row);
    });
  }

  // The panel that came out of the anchor; null once it is popped.
  CloudyPanelRoute<void>? _route;

  // Brings the panel up, or shows in it what it holds by now.
  void _showPanel({bool takesFocus = false}) {
    final builder = widget.panel;
    if (!mounted || builder == null) return;
    final name = widget.semanticLabel ?? widget.words?.call();
    if (_route case final panel?) return panel.show(builder, name);
    _rise();
    final panel = _route = CloudyPanelRoute<void>(
      from: _growth,
      semanticLabel: name,
      takesFocus: takesFocus,
      builder: builder,
    );
    Navigator.of(context).push(panel);
    unawaited(
      panel.popped.then((_) {
        if (!identical(_route, panel)) return;
        _route = null;
        _down();
        updateKeepAlive();
        if (widget.open) widget.onOpenChanged(false);
      }),
    );
  }

  // Takes [panel] away though nobody closed it, whatever has opened in it or
  // over it.
  static void _drop(CloudyPanelRoute<void> panel) {
    final navigator = panel.navigator;
    if (navigator == null || !navigator.mounted || !panel.isActive) return;
    if (!panel.isCurrent) return navigator.removeRoute(panel);
    while (panel.isCurrent) {
      navigator.pop();
    }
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

  void _askOpen({int? aim}) {
    if (_openNow || !widget.opens || !_free) return;
    _aim = aim;
    _up.add(this);
    // One that is pressed is there in the next frame.
    _showPanel();
    widget.onOpenChanged(true);
  }

  // A press on the anchor.
  void _press() {
    if (_openNow) return askClose();
    CloudyPanelRows.picking ? _openByFinger() : _askOpen();
  }

  // The finger may have come down on another row of the panel the anchor is a
  // row of.
  void _openByFinger() {
    _pointerOnAnchor = true;
    _pointerEnded();
    _askOpen();
  }

  @override
  void askClose() {
    if (_route case final panel?) {
      if (panel.isCurrent) panel.navigator!.maybePop();
      return;
    }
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
    // The finger that opened it is the one that picks: no second one does.
    if (!_openNow || _asked || _growth.slide.held) return;
    final action = item.onPressed;
    if (action == null) return;
    _closeToAnchor();
    action();
  }

  // A checkbox row toggles in place: the menu stays open, and focus lands on
  // the row a pointer toggled, unless a text field would lose its keyboard.
  void _toggle(CloudyMenuItem item, FocusNode node) {
    if (!_openNow || _asked || _growth.slide.held) return;
    final (checked, run) = (item.checked, item.onToggled);
    if (checked == null || run == null) return;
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

  // The keys the anchor takes while focus is on it.
  bool _anchorTakes(LogicalKeyboardKey key) {
    if (_focusInRows) return false;
    // A panel has no first and no last row.
    if (widget.panel != null && key != LogicalKeyboardKey.escape) return false;
    return switch (key) {
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.arrowUp => _openNow || widget.opens,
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
      _askOpen(aim: row);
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
                for (final (i, entry) in widget.items.indexed)
                  switch (entry) {
                    CloudyMenuItem() => _scoped(before[i], entry, row++),
                    CloudyMenuDivider() => entry,
                  },
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Even a single letter leaves a full target.
  static const double _least = CloudyControls.hit + 2 * CloudySpace.nested;

  Widget _scoped(bool before, CloudyMenuItem item, int spot) => _RowScope(
    before: before,
    spot: spot,
    node: _rows[spot],
    pick: pick,
    toggle: (item) => _toggle(item, _rows[spot]),
    child: item,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final expanded = widget.expands ? widget.open : null;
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
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: _overlay,
            // A screen reader's tap on the open menu's anchor is no press
            // outside: the anchor toggles the menu itself.
            child: _back.inside(
              active: widget.open,
              CloudySlideOpener(
                slide: _growth.slide,
                // Apple's menu and a panel open by a tap alone.
                mayOpen: () => _free && !cloudyNativeApple(),
                onOpen:
                    _openNow ||
                        !widget.opens ||
                        widget.panel != null ||
                        cloudyNativeApple()
                    ? null
                    : _openByFinger,
                child: CloudyPanelAnchor(
                  growth: _growth,
                  opener: widget.opener,
                  child: _AnchorSemantics(
                    expanded: expanded,
                    natives: _natives,
                    child: CloudyMergedAdditions(
                      natives: _natives,
                      expanded: expanded,
                      child: widget.anchor,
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
}

/// One semantics node for the anchor: its own label, role and actions, with
/// the menu's state as its expanded flag. A native anchor is its own node, the
/// state its expanded status. With no state to tell it is no node at all.
class _AnchorSemantics extends SingleChildRenderObjectWidget {
  const _AnchorSemantics({
    required this.expanded,
    required this.natives,
    required Widget super.child,
  });

  final bool? expanded;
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

  bool? _expanded;
  bool? get expanded => _expanded;
  set expanded(bool? value) {
    if (value == _expanded) return;
    _expanded = value;
    markNeedsSemanticsUpdate();
  }

  @override
  bool get mergesControl => _expanded != null && super.mergesControl;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_expanded == null) config.isSemanticBoundary = false;
    if (mergesControl) config.isExpanded = _expanded;
  }

  @override
  List<DiagnosticsNode> describeExtraControls(int controls) => [
    ErrorSummary('A part with a menu holds no other control.'),
    ErrorDescription(
      'The part given this menu holds $controls controls, which a screen '
      'reader would hear as one.',
    ),
    ErrorHint('Put the others beside the part, each with its own menu.'),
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
        child: CloudyEntries(
          ids: [
            for (final entry in children)
              if (entry case _RowScope(child: final CloudyMenuItem item))
                (item.key ?? item.label, item.acts, item.checked != null)
              else
                #cut,
          ],
          children: children,
        ),
      ),
    ),
  );
}

/// One row. A checkbox row toggles in place and is a menu item checkbox.
class _Row extends StatelessWidget {
  const _Row({required this.item, required this.scope});

  final CloudyMenuItem item;
  final _RowScope scope;

  @override
  Widget build(BuildContext context) {
    final checked = item.checked;
    void press() => checked == null ? scope.pick(item) : scope.toggle(item);
    return CloudyEntry(
      rowKey: ValueKey('cloudyMenuRow:${item.label}'),
      spot: scope.spot,
      label: item.label,
      note: item.note,
      danger: item.danger,
      onPressed: item.acts ? press : null,
      focusNode: scope.node,
      button: false,
      role: checked == null
          ? SemanticsRole.menuItem
          : SemanticsRole.menuItemCheckbox,
      checked: checked,
      leading: switch (item.icon) {
        _ when checked != null => _Box(item),
        final icon? => CloudyIcon(icon),
        null => scope.before ? const SizedBox.shrink() : null,
      },
    );
  }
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
