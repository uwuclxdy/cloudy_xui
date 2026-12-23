// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCommandPalette: the command palette (components.css "---- Command
// palette ----", overlays.md §Command palette, ui.js `initPalette`). A flat
// --backdrop scrim with a CloudyPopover at its top centre, 10% of the window
// down, min(640, width - 32) wide and at most 60% of the window tall: a
// search head, results under tracked group labels, one active row, a keycap
// hint per row. The package filters the rows from the app's query as the
// web's does (every query word has to land on the row's name plus its group's
// label) and owns the no-match line, announced like each active row; the
// query and the open state are the app's. The query field keeps focus for
// the palette's whole life, with no ring: the arrows walk the active row and
// wrap, Home / End jump, Tab steps, Enter runs the row and closes, Escape
// closes, Android back closes it ahead of the page under it
// (panel_back.dart), and focus goes back where it came from. Ctrl / Cmd + K
// opens it from anywhere, as the web's controller does. The entrance is
// `popover-in` from the top centre, the exit `lift-out`, the scrim fading
// with them; reduced motion keeps the fades.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keycap.dart';
import 'package:cloudy_xui/src/label.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/popover.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart'
    show CloudyToastHold, cloudyToastHold;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One command: the row's name, what it runs, an optional glyph and an
/// optional keycap hint (`['G', 'D']`).
@immutable
class CloudyPaletteItem {
  /// Constructs an item.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPaletteItem({
    required this.label,
    required this.onPressed,
    this.icon,
    this.keys,
  });

  /// The command's name, which the query matches.
  final String label;

  /// Runs the command; the palette closes first.
  final VoidCallback onPressed;

  /// The leading glyph, dimmed at rest and full on the active row.
  final CloudyIcons? icon;

  /// The keycap hint at the row's end; the query never matches it.
  final List<String>? keys;
}

/// One group of commands under a tracked label; the query matches the label
/// too, so a group's name pulls every row in it.
@immutable
class CloudyPaletteGroup {
  /// Constructs a group.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPaletteGroup(this.label, this.items);

  /// The group label, painted in caps.
  final String label;

  /// The group's commands, in order.
  final List<CloudyPaletteItem> items;
}

/// The command palette.
///
/// ```dart
/// CloudyCommandPalette(
///   open: open,
///   // an open starts from an empty query, as the web's palette does;
///   // an app opening it from its own control clears the query there too
///   onOpenChanged: (value) => setState(() {
///     open = value;
///     if (value) query = '';
///   }),
///   query: query,
///   onQueryChanged: (value) => setState(() => query = value),
///   placeholder: 'Search commands',
///   groups: [
///     CloudyPaletteGroup('Navigate', [
///       CloudyPaletteItem(label: 'Go to logs', onPressed: showLogs),
///     ]),
///   ],
/// )
/// ```
///
/// It paints nothing where it stands; the open palette floats in the
/// nearest [Overlay].
///
/// On Android, back (the button, or a committed back gesture) with the
/// palette open asks the app to close it as Escape does, the query kept, and
/// leaves the page under it. A screen reader's action on a control outside
/// the palette is a scrim tap. A pop sent from a run, a screen reader's
/// action on another control (after an await too), or a route pushed over
/// the page leaves the page; any other pop of the palette's route while it
/// is open (a timer's, a stream's) closes the palette the same way instead.
/// A [PopScope] or `WillPopScope` vetoing that route's pop hears back first,
/// and the palette stays open. While it is open, `Navigator.canPop` reads
/// true on a first route. A palette mounted above the app's [Navigator], or
/// kept open by the app after asking to close, leaves back to the navigator.
class CloudyCommandPalette extends StatefulWidget {
  /// Constructs a [CloudyCommandPalette].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCommandPalette({
    required this.open,
    required this.onOpenChanged,
    required this.query,
    required this.onQueryChanged,
    required this.groups,
    super.key,
    this.placeholder = '',
  });

  /// Whether the palette is open.
  final bool open;

  /// Asks the app to open (Ctrl / Cmd + K) or close (Escape, a scrim tap, a
  /// run, Android back) the palette.
  final ValueChanged<bool> onOpenChanged;

  /// What the field holds; the package filters the rows from it.
  final String query;

  /// Reports each edit of the field.
  final ValueChanged<String> onQueryChanged;

  /// Every command, grouped.
  final List<CloudyPaletteGroup> groups;

  /// The field's placeholder.
  final String placeholder;

  @override
  State<CloudyCommandPalette> createState() => _CloudyCommandPaletteState();
}

/// The words of a query: lowercased, split on whitespace (ui.js
/// `queryWords`).
List<String> _words(String typed) => typed
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// What a row matches on: its name plus its group's label, lowercased, the
/// whitespace collapsed (ui.js `row.dataset.hay`).
String _hay(CloudyPaletteItem item, CloudyPaletteGroup group) =>
    '${item.label} ${group.label}'.toLowerCase().trim().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );

class _CloudyCommandPaletteState extends State<CloudyCommandPalette>
    with SingleTickerProviderStateMixin {
  /// `.modal-backdrop`'s padding.
  static const double _inset = CloudySpace.s4;

  OverlayPortalController _portal = OverlayPortalController();
  // The web keeps the palette's fades and its scrim under reduced motion, so
  // the OS disable-animations flag must not cut them to the 5% a normal
  // controller runs under it.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);
  late final TextEditingController _text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.query,
      selection: TextSelection.collapsed(offset: widget.query.length),
    ),
  );
  final FocusNode _field = FocusNode(debugLabel: 'CloudyCommandPalette');
  final ScrollController _scroll = ScrollController();
  final GlobalKey _viewport = GlobalKey();
  final Map<CloudyPaletteItem, GlobalKey> _rowKeys = {};
  final Map<CloudyPaletteGroup, GlobalKey> _groupKeys = {};
  final Map<CloudyPaletteItem, FocusNode> _rowNodes = {};
  late final CloudyPanelBack _back = CloudyPanelBack(_ask);
  bool _closing = false;
  bool _mounted = false;
  CloudyMove _entrance = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );
  // The scrim's clock: --dur-near of an open whose spring runs the panel's
  // clock longer, the whole close.
  late final CurvedAnimation _scrimClock = CurvedAnimation(
    parent: _clock,
    curve: Curves.linear,
  );
  // A run or a close asked the app already; set until the next open.
  bool _asked = false;
  // Set by an ask until the frame ends, so a toast the command's own run
  // shows waits out the close the app sends this frame; an app that keeps
  // the palette open lets toasts join, unseen, again.
  bool _askedThisFrame = false;
  // The palette's hold on the toasts from the open until its exit has played.
  CloudyToastHold? _toasts;
  // Whether the palette's subtree is on screen, as its last dependency
  // change read it.
  bool _onScreen = true;
  int _active = 0;
  FocusNode? _returnTo;

  // The web's field is a combobox naming the active row through
  // `aria-activedescendant`; Flutter 3.47 has no such link and its debug
  // semantics checks reject `SemanticsRole.comboBox`, so the row is announced
  // instead. Held by place and name, as the web names a row (two rows of one
  // name still announce); the no-match line sits at -1.
  (int, String)? _announced;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onShortcut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _back.sync();
    // An offstage tab hides the palette with no close: its hold counts
    // nothing while hidden.
    _onScreen = Visibility.of(context);
    _toasts?.onScreen(on: _onScreen);
    // The first open reads the platform and reduced motion, which initState
    // cannot.
    if (_mounted) return;
    _mounted = true;
    if (widget.open) _show();
  }

  @override
  void dispose() {
    _back.release();
    _toasts?.release();
    HardwareKeyboard.instance.removeHandler(_onShortcut);
    _scrimClock.dispose();
    _clock.dispose();
    _text.dispose();
    _field.dispose();
    _scroll.dispose();
    for (final node in _rowNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(CloudyCommandPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query) {
      if (_text.text != widget.query) {
        _text.value = TextEditingValue(
          text: widget.query,
          selection: TextSelection.collapsed(offset: widget.query.length),
        );
      }
      _active = 0;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else if (_active >= _shown().length) {
      // The app shrank its rows under the same query.
      _active = 0;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
    if (widget.open != oldWidget.open) {
      if (widget.open) {
        _show();
      } else {
        _hide();
      }
    }
  }

  // Ctrl / Cmd + K opens the palette whether or not anything names it.
  bool _onShortcut(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyK) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed && !keyboard.isMetaPressed) return false;
    if (!mounted) return false;
    if (!widget.open || _closing) widget.onOpenChanged(true);
    return true;
  }

  void _show() {
    _asked = false;
    // The web resets its announcer on open, so a reopen speaks again.
    _announced = null;
    _returnTo = FocusManager.instance.primaryFocus;
    _closing = false;
    if (!_portal.isShowing) _portal = OverlayPortalController()..show();
    _back.hold(context);
    _active = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final reduce = cloudyReduceMotion(context);
    _entrance = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: reduce,
    );
    _scrimClock.curve = Interval(0, cloudyNearShare(_entrance.duration));
    _clock
      ..duration = _entrance.duration
      ..forward(from: 0);
    _toasts?.changed();
    _toasts ??= cloudyToastHold(
      context,
      // The scrim's clock: in over --dur-near of the open, out over the close.
      open: () => _entrance.duration * cloudyNearShare(_entrance.duration),
      close: () => CloudyMotion.outNear,
      leaving: () => _closing || _askedThisFrame,
      onScreen: _onScreen,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open) _field.requestFocus();
    });
  }

  void _hide() {
    if (!_portal.isShowing || _closing) return;
    _closing = true;
    _back.release();
    _scrimClock.curve = Curves.linear;
    _clock
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
    _toasts?.changed();
    // Focus goes back where it came from, unless the run already moved it.
    if (_field.hasFocus) {
      final back = _returnTo;
      if (back != null && back.context != null && back.canRequestFocus) {
        back.requestFocus();
      } else {
        _field.unfocus();
      }
    }
    _returnTo = null;
  }

  void _onStatus(AnimationStatus status) {
    if (_closing && status == AnimationStatus.completed) {
      _portal.hide();
      _toasts?.release();
      _toasts = null;
      setState(() => _closing = false);
    }
  }

  /// The rows the query keeps, in order, under their groups.
  List<(CloudyPaletteGroup, List<CloudyPaletteItem>)> _filtered() {
    final words = _words(widget.query.trim());
    return [
      for (final group in widget.groups)
        if (group.items
                .where((item) => words.every(_hay(item, group).contains))
                .toList()
            case final rows when rows.isNotEmpty)
          (group, rows),
    ];
  }

  List<CloudyPaletteItem> _shown() => [
    for (final (_, rows) in _filtered()) ...rows,
  ];

  /// The line that names the fix, or null while any row matches or the query
  /// holds no word to name (ui.js `filter`).
  String? _noMatch() {
    final typed = widget.query.trim();
    final words = _words(typed);
    if (words.isEmpty || _shown().isNotEmpty) return null;
    return words.length > 1
        ? "No match for '$typed'. Try fewer words."
        : "No match for '$typed'. Try another word.";
  }

  void _setActive(int index) {
    final shown = _shown();
    if (shown.isEmpty) return;
    final next = (index % shown.length + shown.length) % shown.length;
    if (next != _active) setState(() => _active = next);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(shown, next));
  }

  // Keeps the active row inside the list's own box, never scrolling anything
  // outside it (the web's `scrollIntoBox`); a row that opens its group brings
  // the group's label in with it.
  void _reveal(List<CloudyPaletteItem> shown, int index) {
    if (!mounted || !_scroll.hasClients || index >= shown.length) return;
    final item = shown[index];
    final row = _rowKeys[item]?.currentContext?.findRenderObject();
    final viewport = _viewport.currentContext?.findRenderObject();
    if (row is! RenderBox || viewport is! RenderBox) return;
    final group = _filtered().firstWhere((g) => g.$2.contains(item));
    final opensGroup = group.$2.first == item;
    final topBox = opensGroup
        ? _groupKeys[group.$1]?.currentContext?.findRenderObject()
        : row;
    if (topBox is! RenderBox) return;
    final offset = _scroll.offset;
    final top =
        topBox.localToGlobal(Offset.zero, ancestor: viewport).dy + offset;
    final bottom =
        row.localToGlobal(Offset(0, row.size.height), ancestor: viewport).dy +
        offset;
    final height = viewport.size.height;
    if (top < offset) {
      _scroll.jumpTo(top);
    } else if (bottom > offset + height) {
      _scroll.jumpTo(bottom - height);
    }
  }

  void _runActive() {
    final shown = _shown();
    if (shown.isEmpty || _active >= shown.length) return;
    _run(shown[_active]);
  }

  // The palette names the command and closes; what it does is the app's.
  void _run(CloudyPaletteItem item) {
    if (!_ask()) return;
    item.onPressed();
  }

  /// Asks the app to close once per open.
  bool _ask() {
    if (!widget.open || _closing || _asked) return false;
    _asked = true;
    _askedThisFrame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _askedThisFrame = false;
      _toasts?.changed();
    });
    // Before a run, so a pop the command sends reaches the page.
    _back.release();
    widget.onOpenChanged(false);
    return true;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _setActive(_active + 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _setActive(_active - 1);
    } else if (key == LogicalKeyboardKey.home) {
      _setActive(0);
    } else if (key == LogicalKeyboardKey.end) {
      _setActive(_shown().length - 1);
    } else if (key == LogicalKeyboardKey.tab) {
      // One focusable element, so Tab steps the row instead of leaving.
      _setActive(_active + (HardwareKeyboard.instance.isShiftPressed ? -1 : 1));
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      // The run hands focus back to the opener: the press's hold keeps its
      // repeats from the app.
      if (event is KeyDownEvent) {
        return CloudyKeyVerdict.fire.apply(event, _runActive);
      }
    } else if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _ask();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// What the field names: the no-match line, else the active row, else
  /// nothing.
  (int, String)? _cue(String? noMatch) {
    if (noMatch != null) return (-1, noMatch);
    final shown = _shown();
    return _active < shown.length ? (_active, shown[_active].label) : null;
  }

  void _announce((int, String)? cue) {
    if (cue == _announced) return;
    _announced = cue;
    if (cue == null) return;
    final view = View.of(context);
    final direction = Directionality.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(SemanticsService.sendAnnouncement(view, cue.$2, direction));
    });
  }

  FocusNode _nodeFor(CloudyPaletteItem item) => _rowNodes.putIfAbsent(
    item,
    () => FocusNode(skipTraversal: true, debugLabel: item.label),
  );

  Widget _overlay(BuildContext context) {
    final reduce = cloudyReduceMotion(context);
    final window = MediaQuery.sizeOf(context);
    final noMatch = _noMatch();
    if (!_closing) _announce(_cue(noMatch));
    return Positioned.fill(
      child: _back.inside(
        Stack(
          children: [
            Positioned.fill(
              child: CloudyScrim(
                clock: _scrimClock,
                closing: _closing,
                entered: 0,
                onTap: _ask,
              ),
            ),
            Positioned(
              top: window.height * 0.10,
              left: _inset,
              right: _inset,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 640,
                    maxHeight: window.height * 0.60,
                  ),
                  child: Semantics(
                    key: const ValueKey('cloudyPalettePanel'),
                    role: SemanticsRole.dialog,
                    label: 'Command palette',
                    scopesRoute: true,
                    namesRoute: true,
                    explicitChildNodes: true,
                    child: cloudyPanelMotion(
                      clock: _clock,
                      closing: _closing,
                      reduce: reduce,
                      entrance: _entrance,
                      enter: CloudyPanelMove.popover,
                      exit: CloudyPanelMove.lift,
                      origin: Alignment.topCenter,
                      child: Focus(
                        canRequestFocus: false,
                        skipTraversal: true,
                        onKeyEvent: _onKey,
                        child: CloudyPopover.still(
                          child: Material(
                            type: MaterialType.transparency,
                            child: _Panel(state: this, noMatch: noMatch),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: const SizedBox.shrink(),
    );
  }
}

/// The panel's contents: the search head, then the groups, the no-match line,
/// or neither while nothing is shown and no word was typed, inside the 8px the
/// scroller stops short of the bottom corner.
class _Panel extends StatelessWidget {
  /// Constructs the panel contents.
  // ignore: unnecessary_type_name_in_constructor
  const _Panel({required this.state, required this.noMatch});

  final _CloudyCommandPaletteState state;
  final String? noMatch;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final groups = state._filtered();
    final shown = [for (final (_, rows) in groups) ...rows];
    final line = noMatch;
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(state: state),
          if (line != null)
            Padding(
              key: const ValueKey('cloudyPaletteEmpty'),
              padding: const EdgeInsets.symmetric(
                vertical: CloudySpace.s2,
                horizontal: 14,
              ),
              child: Text(
                line,
                style: CloudyType.scaled(
                  CloudyType.base,
                  scaler,
                ).copyWith(color: p.text3),
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                key: state._viewport,
                controller: state._scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (group, rows) in groups)
                      Padding(
                        key: state._groupKeys.putIfAbsent(group, GlobalKey.new),
                        padding: const EdgeInsets.symmetric(
                          vertical: CloudySpace.s2,
                          horizontal: CloudySpace.s1,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 2,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: CloudySpace.s1,
                                horizontal: 10,
                              ),
                              child: CloudyLabel(group.label),
                            ),
                            for (final item in rows)
                              KeyedSubtree(
                                key: state._rowKeys.putIfAbsent(
                                  item,
                                  GlobalKey.new,
                                ),
                                child: _Row(
                                  item: item,
                                  active: shown.indexOf(item) == state._active,
                                  node: state._nodeFor(item),
                                  onPressed: () => state._run(item),
                                  onHover: () =>
                                      state._setActive(shown.indexOf(item)),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The search head: the glass-dim search glyph, the query field (16/1.4 in
/// --text, no ring: the caret marks it), the Esc keycap, a --line-soft rule
/// under it. The field is the 44px target on every pointer.
class _Head extends StatelessWidget {
  /// Constructs the head.
  // ignore: unnecessary_type_name_in_constructor
  const _Head({required this.state});

  final _CloudyCommandPaletteState state;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final text = CloudyType.scaled(CloudyType.md, scaler).copyWith(height: 1.4);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.lineSoft)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          spacing: CloudySpace.s3,
          children: [
            IconTheme(
              data: IconThemeData(color: p.text4),
              child: const CloudyIcon(
                CloudyIcons.search,
                size: CloudyIconSize.sm,
              ),
            ),
            Expanded(
              child: Semantics(
                expanded: state._shown().isNotEmpty,
                child: TextField(
                  controller: state._text,
                  focusNode: state._field,
                  onChanged: state.widget.onQueryChanged,
                  // set, EditableText keeps focus on Go instead of dropping it
                  // before onSubmitted runs
                  onEditingComplete: state._text.clearComposing,
                  onSubmitted: (_) => state._runActive(),
                  // a press anywhere in the panel keeps focus on the field
                  onTapOutside: (_) {},
                  // a kept query opens with the caret after it; desktop
                  // fields select their text on focus by default
                  selectAllOnFocus: false,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  style: text.copyWith(color: p.text),
                  cursorColor: p.accent,
                  decoration: InputDecoration(
                    hintText: state.widget.placeholder,
                    // the panel's dim text, not the --well-tuned placeholder:
                    // the one placeholder painted straight on a panel
                    hintStyle: text.copyWith(color: p.text4),
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hoverColor: const Color(0x00000000),
                    // the field is the 44px target and centres its line in it
                    constraints: const BoxConstraints(
                      minHeight: CloudyControls.minTarget,
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      vertical: math.max(
                        0,
                        (CloudyControls.minTarget -
                                scaler.scale(text.fontSize!) * text.height!) /
                            2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            cloudyKeycap(context, 'Esc', fill: p.surface2),
          ],
        ),
      ),
    );
  }
}

/// One row: `.menu-item` in the palette. Rest --text-2; the active row the
/// shared active band (--accent-quiet) under the accent label, its glyph at
/// full where the rest dim to --icon-dim. 8px / 10px padding, --r-1 in every
/// state, 40 on a coarse pointer. A pointer over it makes it the active row.
class _Row extends StatelessWidget {
  /// Constructs a row.
  // ignore: unnecessary_type_name_in_constructor
  const _Row({
    required this.item,
    required this.active,
    required this.node,
    required this.onPressed,
    required this.onHover,
  });

  final CloudyPaletteItem item;
  final bool active;
  final FocusNode node;
  final VoidCallback onPressed;
  final VoidCallback onHover;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final platform = Theme.of(context).platform;
    final coarse =
        platform == TargetPlatform.iOS || platform == TargetPlatform.android;
    final label = active ? CloudyMix.accentLabel(p) : p.text2;
    final icon = item.icon;
    final keys = item.keys;
    return MouseRegion(
      onHover: (_) {
        if (!active) onHover();
      },
      // 40 tall on a phone, under the 44 floor: the iOS ring keeps its tap
      // area.
      child: CloudySmallTargets(
        child: CloudyPress(
          key: ValueKey('cloudyPaletteRow:${item.label}'),
          onPressed: onPressed,
          focusNode: node,
          semanticLabel: item.label,
          squash: false,
          selected: active,
          builder:
              (
                context, {
                required hovered,
                required pressed,
                required focused,
              }) => AnimatedContainerPreserved(
                // A `.menu-item`'s background transition, which reduced motion
                // keeps.
                duration: CloudyMotion.tint,
                curve: CloudyMotion.standard,
                // `.menu-item { min-height: var(--space-10) }` on touch.
                constraints: BoxConstraints(
                  minHeight: coarse ? CloudySpace.s10 : 0,
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  color: active ? p.accentQuiet : null,
                  borderRadius: CloudyRadii.all,
                ),
                // `.menu-item`'s `color` transition, which reduced motion
                // keeps.
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: label),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, tint, _) => Row(
                    spacing: CloudySpace.s3,
                    children: [
                      if (icon != null)
                        Opacity(
                          opacity: active ? 1 : p.iconDim,
                          child: IconTheme(
                            data: IconThemeData(color: tint ?? label),
                            child: CloudyIcon(icon, size: CloudyIconSize.sm),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CloudyType.scaled(
                            CloudyType.base,
                            scaler,
                          ).copyWith(color: tint ?? label),
                        ),
                      ),
                      if (keys != null && keys.isNotEmpty)
                        Row(
                          spacing: CloudySpace.s1,
                          children: [
                            for (final (i, key) in keys.indexed)
                              KeyedSubtree(
                                key: ValueKey(i),
                                child: cloudyKeycap(
                                  context,
                                  key,
                                  fill: p.surface2,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
