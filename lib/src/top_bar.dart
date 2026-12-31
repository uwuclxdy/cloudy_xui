// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTopBar: a page's head. It takes data, not widgets, for what Apple's own
// bar draws on iOS 26+, and a few small widgets beside it for what no bar of
// Apple's holds.
//
// Drawn by the package it stands on the page with no ground of its own: the way
// in or back at the start, over the column a list keeps its marks in, then the
// mark and the name of the page over the meta line, then what the page can do.
// The one heading of a page that goes nowhere back is large.
//
// When its controls do not fit its own width, it gives way in this order, each
// step only while the rest still does not fit: the trailing actions fold into
// one overflow menu, the last ones first and the CTA after every action, and
// only then does the title cut to `…`. A step takes its room in the frame it
// lands; what leaves fades out where it stood, and what stays glides.
//
// On iOS with Liquid Glass (26+) it is a UINavigationBar in a platform view
// (native_bar.dart): Apple's glass and adaptive item colours, Onest, the
// sprite glyphs and the sapphire CTA, over the page-colour fade. The way back
// is its leading item there, and the mark, the meta line and the end lie on a
// line of ours under it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/head_details.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/opening.dart'
    show CloudyHero, CloudyOpenerScope, CloudyOpening, cloudyOpeningOf;
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/settling.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tab_pages.dart' show CloudyTabPages;
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Apple's UINavigationBar height before the native bar reports its own: 54,
/// as the iOS 27 simulator reported it (116 under a 62pt status bar).
const double cloudyNativeTopBarHeight = 54;

/// The place a row gives its mark, and what parts it from the row's text.
const double _mark = 20;
const double _beside = 10;

/// The glyph of an icon that stands alone, and of one beside a word.
const double _glyph = 18;
const double _glyphBeside = 16;
const double _glyphGap = 9;

double _line(TextStyle style, TextScaler scaler) =>
    (scaler.scale(style.fontSize!) * style.height! - precisionErrorTolerance)
        .ceilToDouble();

/// Whether [bar] names one thing rather than a whole tab: such a name is set
/// as it is in the row that opened the page.
bool _names(CloudyTopBar bar) => bar.onBack != null || bar.mark != null;

TextStyle _titleStyle(CloudyTopBar bar) =>
    _names(bar) ? CloudyType.name : CloudyType.title;

/// The arrow that says a title can be pressed: it only points, so it is lower
/// than any glyph that does something.
const double _arrow = 12;

/// The meta line stands as close under the name as a note does: a pill on it
/// reaches [_pillOver] past it above and below.
double _metaHeight(TextScaler scaler) => _line(CloudyType.note, scaler);

const double _pillOver = (CloudyControls.pill - 18) / 2;

double _secondLine(CloudyTopBar bar, TextScaler scaler) => switch (bar.meta) {
  null => 0,
  String() => _line(CloudyType.note, scaler),
  Widget() => _metaHeight(scaler) + 2 * _pillOver,
  _ => 0,
};

/// A word handed in as a [Text], set the way the package sets a word that
// stands on a page read from the right.
Widget? _turned(Widget? word) => switch (word) {
  Text(
    :final data,
    :final style,
    :final textAlign,
    :final maxLines,
    :final softWrap,
    :final overflow,
  ) =>
    CloudyOwnWay(
      data ?? '',
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      softWrap: softWrap,
      overflow: overflow,
    ),
  _ => word,
};

// The plain text [CloudyTopBar.meta] holds; null for a widget.
String? _metaText(CloudyTopBar bar) => switch (bar.meta) {
  final String text => text,
  _ => null,
};

/// The widget [CloudyTopBar.meta] holds; null for a plain text.
Widget? _metaWidget(CloudyTopBar bar) => switch (bar.meta) {
  final Widget widget => widget,
  _ => null,
};

// Whether a page had one under it while it was open. One that leaves has lost
// its place among the others, and may go together with all that lay under it.
final Expando<bool> _pushed = Expando();

/// [bar] as it stands at [context]: with the way back of a page that was pushed
/// over another, unless a [menu] stands at its start or it is the head of one
/// tab of that page. A route is asked for a page under it and never whether it
/// can pop: an open menu makes that true.
CloudyTopBar _withBack(
  BuildContext context,
  CloudyTopBar bar, {
  required bool menu,
}) {
  if (bar.onBack != null || !bar.back || menu) return bar;
  final route = ModalRoute.of(context);
  if (route is! PageRoute<Object?>) return bar;
  if (route.isActive) _pushed[route] = !route.isFirst;
  if (!(_pushed[route] ?? route.impliesAppBarDismissal)) return bar;
  final page = route.subtreeContext;
  var tab = false;
  context.visitAncestorElements((element) {
    tab = element.widget is CloudyTabPages;
    return !tab && element != page;
  });
  return tab ? bar : bar._going(() => Navigator.of(context).maybePop());
}

/// The package-drawn [bar]'s own height: a head's, or what its lines need at a
/// larger text size. The OS inset above it is not included.
double _heightOf(BuildContext context, CloudyTopBar bar) {
  final scaler = MediaQuery.textScalerOf(context);
  final style = _titleStyle(bar);
  final lines =
      (bar.title == null ? 0 : _line(style, scaler)) + _secondLine(bar, scaler);
  // One that is pressed keeps room over and under its lines for its ground.
  final round = bar.details == null ? 0 : CloudySpace.nested;
  return math.max(CloudyControls.head, lines + round);
}

/// How far the line under Apple's bar reaches below it; 0 with none.
double _metaUnder(BuildContext context, CloudyTopBar bar) =>
    _metaWidget(bar) == null && bar.mark == null && bar.end == null
    ? 0
    : math.max(
            _mark,
            _metaHeight(MediaQuery.textScalerOf(context)) + 2 * _pillOver,
          ) +
          CloudySpace.edge;

@internal
/// The menu a side menu hands the top bars of its page, for the bar's start:
/// [item], drawn as a button and sent as Apple's leading item; null for none.
/// Internal.
class CloudyTopBarMenu extends InheritedWidget {
  @internal
  /// Constructs a [CloudyTopBarMenu].
  const CloudyTopBarMenu({required this.item, required super.child, super.key});

  /// The menu: its glyph, its name, its focus node and what a press does.
  final CloudyBarItem? item;

  /// The nearest page's menu; null on a page without one.
  static CloudyTopBarMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyTopBarMenu>();

  @override
  bool updateShouldNotify(CloudyTopBarMenu oldWidget) =>
      item?.focusNode != oldWidget.item?.focusNode ||
      item?.label != oldWidget.item?.label ||
      item?.icon != oldWidget.item?.icon ||
      item?.onPressed != oldWidget.item?.onPressed;
}

/// A page's head: the way in or back, the name, the meta line, the actions and
/// the one filled CTA, every one optional.
///
/// It goes into `CloudyScreen(head:)`, where Apple's bar on iOS 26+ floats over
/// what scrolls. Under a `CloudySideMenu` it draws the menu's button at its
/// start by itself, and on a page that was pushed the arrow back ([back]).
///
/// ```dart
/// CloudyTopBar(
///   title: 'Fix the login loop',
///   mark: const CloudyStateMark(CloudyMarkState.working),
///   meta: const Text('3 people'),
///   details: const CloudyRow('Started', note: 'Today at 9:40'),
///   actions: [
///     CloudyBarItem(
///       icon: CloudyIcons.search,
///       label: 'Search',
///       onPressed: () {},
///     ),
///   ],
/// )
/// ```
///
/// Where its own width cannot hold everything, it gives way in this order, each
/// step only while the rest still does not fit: the actions fold into one
/// overflow menu button, the last ones first, the CTA after every action, each
/// a row of the menu with its label, icon and callback, one with a menu or a
/// panel of its own opening that out of the same button; only then does the
/// title cut to `…` on one line, read whole by a screen reader. A lone icon
/// action never folds: the button that would hold it is as wide. At large text
/// the bar grows taller. Apple's bar handles its own.
class CloudyTopBar extends StatefulWidget {
  /// Constructs a [CloudyTopBar].
  const CloudyTopBar({
    super.key,
    this.title,
    this.titleTag,
    this.mark,
    this.meta,
    this.end,
    this.details,
    this.spokenMeta,
    this.back = true,
    this.onBack,
    this.actions = const [],
    this.cta,
  });

  // The same bar with a way back.
  CloudyTopBar _going(VoidCallback onBack) => CloudyTopBar(
    title: title,
    titleTag: titleTag,
    mark: mark,
    meta: meta,
    end: end,
    details: details,
    spokenMeta: spokenMeta,
    onBack: onBack,
    actions: actions,
    cta: cta,
  );

  /// The page's name. With an arrow back or a [mark] it is set as the name of
  /// one thing, else as the large heading of a tab.
  final String? title;

  /// The tag the title travels by, when the page grows out of a row whose own
  /// name wears a `CloudyHero` with the same tag. Null is `'name'` where the
  /// bar names one thing (an arrow back or a [mark]); both sides travel only
  /// when they say the same words, or one gives none. Apple's bar moves none.
  final Object? titleTag;

  /// A small drawing before the title, 20px: a state, a portrait.
  final Widget? mark;

  /// One line under the title: a plain text, or widgets — a pill, a folder, a
  /// branch. Its text takes the note's style by itself, and it has the title's
  /// width. A widget may reach past the note's height above and below, as a
  /// pill does; a plain text stays on the note's line, and on iOS 26+ it is
  /// Apple's bar's own second line.
  final Object? meta;

  /// One small thing before the actions: a figure, a ring.
  final Widget? end;

  /// What the head opens into when the title is pressed: the head goes on
  /// downwards over the page, as one piece with this. It stands on the head's
  /// ground, without one of its own; rows, meters and whatever goes into a
  /// `CloudyBlockRow` lie in it as in a block. A press beside it, Escape,
  /// Android's back or the title close it. On iOS 26+ an item of Apple's bar
  /// opens it.
  final Widget? details;

  /// What a screen reader says of [meta] while the title can be pressed: the
  /// press then speaks for all of it.
  final String? spokenMeta;

  /// Whether a page that was pushed over another has an arrow back at the bar's
  /// start by itself, on every platform. It does what Android's back does: a
  /// `PopScope` hears it first. There is none on the first page of a navigator,
  /// in a sheet, a dialog or a panel, in the head of one page of a
  /// `CloudyTabPages`, and where a side menu's button stands.
  final bool back;

  /// What the arrow back does instead, a way of the app's own: a page inside
  /// this one that closes. The arrow then stands on any page. Apple's bar has
  /// one leading place, which the button of a side menu takes. The system back
  /// and the edge swipe pop the route without it, so work beyond the pop (a
  /// save, a discard confirm) belongs in a `PopScope`, never here.
  final VoidCallback? onBack;

  /// The trailing actions: one shared capsule on Apple's bar.
  final List<CloudyBarItem> actions;

  /// The bar's one filled call to action, after the actions.
  final CloudyBarItem? cta;

  @override
  State<CloudyTopBar> createState() => _CloudyTopBarState();
}

class _CloudyTopBarState extends State<CloudyTopBar> {
  late final CloudyGlassSupport _support;
  final _DetailsHandle _details = _DetailsHandle();

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    _details.dispose();
    super.dispose();
  }

  void _onSupport() => setState(() {});

  void _checkMeta() {
    final meta = widget.meta;
    assert(
      meta == null || meta is String || meta is Widget,
      'CloudyTopBar: meta takes a String or a Widget, not '
      '${meta.runtimeType}; pass a String or one Widget, wrapping several '
      'in a Row',
    );
  }

  @override
  Widget build(BuildContext context) {
    _checkMeta();
    final bar = _withBack(
      context,
      widget,
      menu: CloudyTopBarMenu.maybeOf(context)?.item != null,
    );
    final drawn = cloudyNativeApple()
        ? _NativeTopBar(bar: bar, details: _details)
        : CustomPaint(
            painter: CloudyHeadGround(
              _details,
              CloudyTokens.of(context).palette,
            ),
            child: _PackageTopBar(bar: bar, details: _details),
          );
    return _Details(handle: _details, content: widget.details, child: drawn);
  }
}

/// The fade under Apple's bar: the page colour, solid through the OS
/// inset (the status bar), clear at the bar's bottom edge.
Widget _fade(
  Color bg, {
  required double inset,
  required double extent,
  double? words,
}) => CloudyBarFade(
  key: const ValueKey('cloudyTopBarFade'),
  color: bg,
  inset: inset,
  extent: extent,
  bottom: false,
  words: words,
);

const Key _ctaKey = ValueKey('cta');

/// Tells the actions of one bar from each other, from one build to the next.
///
/// An action is told from the list's others by its name and whether it is a
/// word, and by its turn among equal ones, so it keeps its button when the list
/// moves it. One with a menu or a panel keeps it under another name too, its
/// id, its rows or its drawing telling it from the others that came or have a
/// new one: a count in its label would shut the menu it counts in.
class _ActionKeys {
  List<({Object name, Key key, CloudyBarItem item})> _was = const [];

  List<Key> of(List<CloudyBarItem> actions) {
    final seen = <(String, bool), int>{};
    final names = [
      for (final item in actions)
        (
          (item.label, item.icon == null),
          seen.update(
            (item.label, item.icon == null),
            (n) => n + 1,
            ifAbsent: () => 0,
          ),
        ),
    ];
    final known = {for (final was in _was) was.name: was.key};
    final left = [
      for (final was in _was)
        if (was.item.opens && !names.contains(was.name)) was,
    ];
    final fresh = [
      for (final (i, item) in actions.indexed)
        if (item.opens && !known.containsKey(names[i])) i,
    ];
    // The most alike first; those with nothing in common only where as many
    // have come as have gone.
    for (var least = 6; least >= 0 && fresh.isNotEmpty; least--) {
      if (least == 0 && left.length != fresh.length) break;
      for (final i in [...fresh]) {
        final was = left
            .where((was) => _alike(was.item, actions[i]) >= least)
            .firstOrNull;
        if (was == null) continue;
        known[names[i]] = was.key;
        left.remove(was);
        fresh.remove(i);
      }
    }
    final keys = <Key>[];
    for (final name in names) {
      final key = known[name] ?? ValueKey(name);
      keys.add(keys.contains(key) ? UniqueKey() : key);
    }
    _was = [
      for (final (i, item) in actions.indexed)
        (name: names[i], key: keys[i], item: item),
    ];
    return keys;
  }

  // How much [now] looks like [was] under another name: its id or its label
  // settles it, then come the rows of its menu and its drawing. Under zero for
  // another id, and for a panel that was a menu.
  static int _alike(CloudyBarItem was, CloudyBarItem now) {
    if (was.id != now.id || (was.menu == null) != (now.menu == null)) return -1;
    if (now.id != null || was.label == now.label) return 6;
    List<String> rows(CloudyBarItem item) => [
      for (final row in [...?item.menu].whereType<CloudyMenuItem>()) row.label,
    ];
    final (before, after) = (rows(was), rows(now));
    final drawn = now.icon != null && was.icon == now.icon ? 1 : 0;
    if (now.menu != null && listEquals(before, after)) return 4 + drawn;
    return (after.any(before.contains) ? 2 : 0) + drawn;
  }
}

/// What the bar itself opens for an item: under the item's name, its rows, or
/// its panel. Kept as it was last while that closes.
typedef _Opens = ({
  String name,
  List<CloudyMenuEntry> rows,
  WidgetBuilder? panel,
});

const _Opens _opensNothing = (name: '', rows: [], panel: null);

_Opens _opensOf(CloudyBarItem item) => (
  name: item.label,
  rows: item.menu ?? const [],
  panel: item.menu == null ? item.panel : null,
);

// MARK: Apple's bar

class _NativeTopBar extends StatefulWidget {
  /// Constructs the native top bar.
  const _NativeTopBar({required this.bar, required this.details});

  final CloudyTopBar bar;
  final _DetailsHandle details;

  @override
  State<_NativeTopBar> createState() => _NativeTopBarState();
}

/// The items Apple's bar shows: the page's menu or its way back, the actions,
/// what opens the details, the CTA.
typedef _BarItems = ({
  CloudyBarItem? menu,
  List<CloudyBarItem> actions,
  CloudyBarItem? cta,
});

class _NativeTopBarState extends State<_NativeTopBar> {
  double? _extent;
  double? _words;
  CloudyBarItem? _menu;

  // What Apple's bar shows: the bar's items once every glyph they carry has
  // settled, until then the ones it showed last, so a new glyph never takes
  // the bar off screen. Null until the first set settles: no view before.
  _BarItems? _shown;

  // The glyph load in flight; its end syncs again.
  Future<void>? _loading;

  // The item whose menu Apple shows, or whose panel is up, by its key.
  final _ActionKeys _keys = _ActionKeys();
  List<Key> _shownKeys = const [];
  Key? _opened;
  _Opens _opens = _opensNothing;

  // Apple's bar has one leading place: the menu's, else the way back's.
  _BarItems get _items {
    final bar = widget.bar;
    final words = MaterialLocalizations.of(context);
    return (
      menu:
          _menu ??
          (bar.onBack == null
              ? null
              : CloudyBarItem(
                  icon: Directionality.of(context) == TextDirection.ltr
                      ? CloudyIcons.chevronLeft
                      : CloudyIcons.chevronRight,
                  label: words.backButtonTooltip,
                  onPressed: bar.onBack,
                )),
      actions: [
        ...bar.actions,
        if (bar.details != null)
          CloudyBarItem(
            icon: CloudyIcons.chevronDown,
            label: bar.title ?? words.moreButtonTooltip,
            onPressed: widget.details.toggle,
          ),
      ],
      cta: bar.cta,
    );
  }

  Iterable<CloudyIcons> get _icons {
    final items = _items;
    return [
      for (final item in [?items.menu, ...items.actions, ?items.cta])
        ?item.icon,
    ];
  }

  @override
  void didUpdateWidget(_NativeTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _menu = CloudyTopBarMenu.maybeOf(context)?.item;
    _sync();
  }

  /// Shows the bar's items once every glyph they carry has settled, and
  /// loads the ones that have not.
  void _sync() {
    if (_icons.every(cloudyBarGlyphSettled)) {
      _shown = _items;
      return;
    }
    if (_loading != null) return;
    // A glyph that fails to render is reported there and its item shows
    // without it.
    final loading = _loading = cloudyBarGlyphs(_icons);
    unawaited(
      loading.then((_) {
        _loading = null;
        if (mounted) setState(_sync);
      }),
    );
  }

  Map<String, Object?> _item(CloudyBarItem item) => {
    'label': item.label,
    'enabled': item.acts,
    'icon': item.icon == null ? null : cloudyBarGlyph(item.icon!),
  };

  String _signature(CloudyBarItem? item) =>
      item == null ? '-' : '${item.label}|${item.icon?.name}|${item.acts}';

  // A press runs the item the bar showed under it.
  VoidCallback? _onEvent(String method, Object? arguments) {
    final shown = _shown!;
    final menu = shown.menu;
    return switch ((method, arguments)) {
      ('menu', _) when menu != null => () => menu.onPressed?.call(),
      ('cta', _) => () => _press(shown.cta, _ctaKey),
      ('action', {'index': final int index})
          when index >= 0 && index < shown.actions.length =>
        () => _press(shown.actions[index], _shownKeys[index]),
      _ => null,
    };
  }

  void _press(CloudyBarItem? item, Key key) {
    if (item == null || !item.opens) return item?.onPressed?.call();
    if (item.acts) setState(() => _opened = key);
  }

  // Apple's menu and a panel hang from the bar's end: where Apple has drawn the
  // item is not told.
  Widget _menuPlace(_BarItems shown) {
    _shownKeys = _keys.of(shown.actions);
    final item = switch (_shownKeys.indexWhere((key) => key == _opened)) {
      -1 => _opened == _ctaKey ? shown.cta : null,
      final at => shown.actions[at],
    };
    if (item != null && item.opens && item.acts) {
      _opens = _opensOf(item);
    } else {
      _opened = null;
    }
    return Positioned.directional(
      textDirection: Directionality.of(context),
      end: CloudySpace.edge,
      bottom: 0,
      child: IgnorePointer(
        child: CloudyAnchoredMenu(
          open: _opened != null,
          opens: false,
          expands: false,
          // Apple's bar takes no key.
          byFinger: true,
          onOpenChanged: (_) => setState(() => _opened = null),
          semanticLabel: _opens.name,
          items: _opens.rows,
          panel: _opens.panel,
          anchor: const SizedBox.square(dimension: CloudyControls.hit),
        ),
      ),
    );
  }

  void _onExtent(double extent, double? words) => setState(() {
    _extent = extent;
    _words = words;
  });

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's colours in the app's theme, not the OS appearance.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final inset = MediaQuery.paddingOf(context).top;
    final extent = _extent ?? inset + cloudyNativeTopBarHeight;
    final bar = widget.bar;
    final shown = _shown;
    final under = _metaUnder(context, bar);
    final own = SizedBox(
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ListenableBuilder(
            listenable: widget.details,
            builder: (context, _) => _fade(
              cloudyHeadGround(p, widget.details.value),
              inset: inset,
              extent: extent,
              words: _metaText(bar) == null ? null : _words,
            ),
          ),
          if (shown != null)
            CloudyNativeBar(
              name: 'top bar',
              viewType: 'cloudy_xui/navbar',
              payload: {
                'title': bar.title,
                'subtitle': _metaText(bar),
                'menu': shown.menu == null ? null : _item(shown.menu!),
                'actions': [for (final item in shown.actions) _item(item)],
                'cta': shown.cta == null ? null : _item(shown.cta!),
                'accent': p.accent.toARGB32(),
                'onAccent': p.onAccent.toARGB32(),
                'textDisabled': p.textDisabled.toARGB32(),
                'dark': dark,
                'inset': inset,
              },
              signature: [
                bar.title,
                _metaText(bar),
                _signature(shown.menu),
                for (final item in shown.actions) _signature(item),
                _signature(shown.cta),
                p.accent.toARGB32(),
                p.onAccent.toARGB32(),
                p.textDisabled.toARGB32(),
                dark,
                inset,
              ].join('\n'),
              onEvent: _onEvent,
              onExtent: _onExtent,
            ),
          if (shown != null) _menuPlace(shown),
        ],
      ),
    );
    if (under == 0) return own;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        own,
        ListenableBuilder(
          listenable: widget.details,
          builder: (context, line) => ColoredBox(
            color: cloudyHeadGround(p, widget.details.value),
            child: line,
          ),
          child: SizedBox(
            height: under,
            child: _UnderBar(bar: bar),
          ),
        ),
      ],
    );
  }
}

/// What Apple's bar has no place for, on a line of ours under it.
class _UnderBar extends StatelessWidget {
  const _UnderBar({required this.bar});

  final CloudyTopBar bar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: CloudySpace.text,
      right: CloudySpace.text,
      bottom: CloudySpace.edge,
    ),
    child: Row(
      spacing: _beside,
      children: [
        ?bar.mark,
        Expanded(child: _MetaText(child: _metaWidget(bar) ?? const SizedBox())),
        ?bar.end,
      ],
    ),
  );
}

/// The style the meta line is written in: figures of one width, and other words
/// cross over where they stand.
class _MetaText extends StatelessWidget {
  const _MetaText({
    required this.child,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: CloudyType.note.copyWith(
      color: CloudyTokens.of(context).palette.text4,
      fontFeatures: CloudyType.tnum,
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    child: CloudySwap(
      state: cloudyWordsOf(child),
      inTurn: true,
      alignment: alignment,
      child: child,
    ),
  );
}

// MARK: the package's bar

/// An action as its icon alone, in the box a finger needs, with its ground in
/// the middle of it. One that [leads] has its ground at the box's start, over
/// the edge of the blocks under the bar.
class _IconPress extends StatelessWidget {
  const _IconPress(this.item, {this.leads = false, this.press});

  final CloudyBarItem item;
  final bool leads;

  /// The press's own key: the same one as an icon and as a word.
  final Key? press;

  static const EdgeInsetsGeometry _round = EdgeInsets.all(CloudySpace.loose);
  static const EdgeInsetsGeometry _before = EdgeInsetsDirectional.fromSTEB(
    0,
    CloudySpace.loose,
    2 * CloudySpace.loose,
    CloudySpace.loose,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final ink = item.acts ? p.text3 : p.textDisabled;
    final inset = leads ? _before : _round;
    final glyph = CloudySwap(
      state: item.icon,
      inTurn: true,
      grows: true,
      focus: false,
      alignment: Alignment.center,
      child: CloudyClock(
        builder: (context, vsync) => CloudyTinted(
          vsync: vsync,
          colour: ink,
          child: IconTheme(
            data: IconThemeData(color: ink, size: _glyph),
            child: CloudyIcon(item.icon!),
          ),
        ),
      ),
    );
    return CloudyPressable(
      key: press,
      onPressed: item.onPressed,
      menu: item.menu,
      panel: item.panel,
      semanticLabel: item.label,
      focusNode: item.focusNode,
      id: item.id,
      groundInset: inset,
      child: Container(
        width: CloudyControls.hit,
        height: CloudyControls.hit,
        padding: inset,
        child: Center(
          child: leads
              ? _HeadSign(opening: cloudyOpeningOf(context), child: glyph)
              : glyph,
        ),
      ),
    );
  }
}

// A sign that leads a head: it goes while a word of the page lies over it, and
// comes back as the word clears it.
class _HeadSign extends SingleChildRenderObjectWidget {
  const _HeadSign({required this.opening, required super.child});

  final CloudyOpening? opening;

  @override
  _RenderHeadSign createRenderObject(BuildContext context) =>
      _RenderHeadSign(opening);

  @override
  void updateRenderObject(BuildContext context, _RenderHeadSign renderObject) =>
      renderObject.take(opening);
}

class _RenderHeadSign extends RenderProxyBox {
  _RenderHeadSign(this._opening);

  CloudyOpening? _opening;
  double _shows = 1;

  void take(CloudyOpening? opening) {
    if (identical(opening, _opening)) return;
    if (attached) _opening?.removeListener(_moved);
    _opening = opening;
    if (attached) opening?.addListener(_moved);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opening?.addListener(_moved);
  }

  @override
  void detach() {
    _opening?.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    final shows = _opening?.headSignShows(this) ?? 1;
    if (shows == _shows) return;
    _shows = shows;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shows = _shows = _opening?.headSignShows(this) ?? 1;
    if (shows >= 1) {
      super.paint(context, offset);
    } else if (shows > 0) {
      context.pushOpacity(
        offset,
        (shows * 255).round(),
        (context, offset) => super.paint(context, offset),
      );
    }
  }
}

/// An action as its word, and the one filled press of the bar.
class _WordPress extends StatelessWidget {
  const _WordPress(this.item, {this.filled = false, this.press});

  final CloudyBarItem item;
  final bool filled;

  /// See [_IconPress.press].
  final Key? press;

  static const EdgeInsets _pad = EdgeInsets.symmetric(
    horizontal: CloudySpace.inset,
    vertical: 10,
  );

  static TextStyle _style({required bool filled}) => filled
      ? CloudyType.row.copyWith(fontWeight: CloudyType.w600)
      : CloudyType.row;

  static double widthOf(
    CloudyBarItem item,
    TextScaler scaler,
    TextDirection direction, {
    required bool filled,
  }) =>
      _widthOf(item.label, _style(filled: filled), scaler, direction) +
      (item.icon == null ? 0 : _glyphBeside + _glyphGap) +
      _pad.horizontal +
      2 * _gap;

  /// As much as an icon keeps round its ground.
  static const double _gap = CloudySpace.loose;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final off = !item.acts;
    final live = filled && !off;
    final ink = off
        ? p.textDisabled
        : filled
        ? p.inkOnEye
        : p.text2;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _gap),
      child: CloudyPressable(
        key: press,
        onPressed: item.onPressed,
        menu: item.menu,
        panel: item.panel,
        semanticLabel: item.label,
        focusNode: item.focusNode,
        id: item.id,
        fill: live ? p.eye : p.surface1,
        pressedFill: live ? cloudyOneUp(p.eye, p.inkOnEye, p) : p.surface2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CloudyControls.button),
          child: Padding(
            padding: _pad,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _glyphGap,
              children: [
                if (item.icon case final icon?)
                  IconTheme(
                    data: IconThemeData(color: ink, size: _glyphBeside),
                    child: CloudyIcon(icon),
                  ),
                CloudyLetters(
                  style: _style(filled: filled),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    style: _style(filled: filled).copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double _widthOf(
  String text,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textScaler: scaler,
    textDirection: direction,
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

/// How much of the bar's end a width holds: the first `shown` actions, and the
/// CTA; the rest is in the overflow menu.
typedef _Fit = ({int shown, bool cta});

_Fit _fit({
  required double room,
  required List<double> actions,
  required double? cta,
}) {
  final all = <_Fit>[
    for (var shown = actions.length; shown >= 0; shown--)
      (shown: shown, cta: cta != null),
    if (cta != null) (shown: 0, cta: false),
  ];
  double widthOf(_Fit fit) {
    var width = fit.cta ? cta! : 0.0;
    for (var i = 0; i < fit.shown; i++) {
      width += actions[i];
    }
    final folds = fit.shown < actions.length || (cta != null && !fit.cta);
    return folds ? width + CloudyControls.hit : width;
  }

  var least = all.first;
  for (final fit in all) {
    if (widthOf(fit) <= room) return fit;
    if (widthOf(fit) < widthOf(least)) least = fit;
  }
  return least;
}

class _PackageTopBar extends StatefulWidget {
  /// Constructs the package-drawn top bar.
  const _PackageTopBar({required this.bar, required this.details});

  final CloudyTopBar bar;
  final _DetailsHandle details;

  @override
  State<_PackageTopBar> createState() => _PackageTopBarState();
}

class _PackageTopBarState extends State<_PackageTopBar> {
  final _ActionKeys _keys = _ActionKeys();

  // The folded item whose menu or panel came out of "more", by its key.
  Key? _opened;
  _Opens _opens = _opensNothing;
  bool _byFinger = false;

  void _open(Key key) => setState(() {
    _opened = key;
    _byFinger = !cloudyKeyFiring && !MediaQuery.accessibleNavigationOf(context);
  });

  void _shut() => setState(() => _opened = null);

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final menu = CloudyTopBarMenu.maybeOf(context)?.item;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final words = MaterialLocalizations.of(context);
    final height = _heightOf(context, bar);
    final back = bar.onBack;
    final leads = (menu == null ? 0 : 1) + (back == null ? 0 : 1);
    final start = leads == 0
        ? CloudySpace.text
        : CloudySpace.edge + leads * CloudyControls.hit;
    final cta = bar.cta;
    // A button brings air of its own, so its ground ends where the page's
    // blocks do; words end where the page's words do.
    final acts = bar.actions.isNotEmpty || cta != null;
    final farEnd = acts ? CloudySpace.loose : CloudySpace.text;
    final opens = bar.details != null;
    final round = EdgeInsetsDirectional.only(
      start: opens && leads > 0 ? CloudySpace.loose : 0,
      end: opens && acts ? CloudySpace.between : 0,
    );
    final titleWidth = math.max(
      bar.title == null
          ? 0.0
          : _widthOf(bar.title!, _titleStyle(bar), scaler, direction),
      _metaText(bar) == null
          ? 0.0
          : _widthOf(_metaText(bar)!, CloudyType.note, scaler, direction),
    );
    final wants =
        start +
        (bar.mark == null ? 0 : _mark + _beside) +
        titleWidth +
        (opens ? _chevron : 0) +
        round.horizontal +
        farEnd;
    return CloudyReadingOrder(
      child: SizedBox(
        height: MediaQuery.paddingOf(context).top + height,
        child: SafeArea(
          bottom: false,
          left: false,
          right: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fit = _fit(
                room: constraints.maxWidth - wants,
                actions: [
                  for (final item in bar.actions)
                    if (item.icon == null)
                      _WordPress.widthOf(item, scaler, direction, filled: false)
                    else
                      CloudyControls.hit,
                ],
                cta: cta == null
                    ? null
                    : _WordPress.widthOf(cta, scaler, direction, filled: true),
              );
              return CloudySettleIn(
                child: Row(
                  children: [
                    const SizedBox(width: CloudySpace.edge),
                    CloudySwap(
                      inTurn: true,
                      alignment: AlignmentDirectional.centerStart,
                      child: menu == null
                          ? null
                          : _IconPress(menu, leads: true),
                    ),
                    CloudySwap(
                      inTurn: true,
                      alignment: AlignmentDirectional.centerStart,
                      child: back == null
                          ? null
                          : _IconPress(
                              CloudyBarItem(
                                icon: direction == TextDirection.ltr
                                    ? CloudyIcons.arrowLeft
                                    : CloudyIcons.arrowRight,
                                label: words.backButtonTooltip,
                                onPressed: back,
                              ),
                              leads: true,
                            ),
                    ),
                    SizedBox(
                      width: leads == 0
                          ? CloudySpace.text - CloudySpace.edge
                          : 0,
                    ),
                    Expanded(
                      child: _Middle(
                        bar: bar,
                        details: widget.details,
                        round: round,
                        // Over the edges of the blocks under the bar where
                        // nothing stands beside it.
                        reach: EdgeInsetsDirectional.only(
                          start: leads > 0
                              ? CloudySpace.loose
                              : CloudySpace.inset,
                          end: acts ? 0 : CloudySpace.inset,
                        ),
                      ),
                    ),
                    _end(fit, words, constraints.maxWidth),
                    SizedBox(width: farEnd),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _end(_Fit fit, MaterialLocalizations words, double width) {
    final bar = widget.bar;
    final keys = _keys.of(bar.actions);
    final cta = bar.cta;
    final folded = [
      for (var i = fit.shown; i < bar.actions.length; i++)
        (keys[i], bar.actions[i]),
      if (cta != null && !fit.cta) (_ctaKey, cta),
    ];
    final opened = folded.where((f) => f.$1 == _opened).firstOrNull?.$2;
    if (opened != null && opened.opens && opened.acts) {
      _opens = _opensOf(opened);
    } else {
      _opened = null;
    }
    Widget action(int i) {
      final item = bar.actions[i];
      final press = GlobalObjectKey(keys[i]);
      return KeyedSubtree(
        key: keys[i],
        child: item.icon == null
            ? _WordPress(item, press: press)
            : _IconPress(item, press: press),
      );
    }

    return CloudyGlideRow(
      children: [
        for (var i = 0; i < fit.shown; i++) action(i),
        if (cta != null && fit.cta)
          KeyedSubtree(key: _ctaKey, child: _WordPress(cta, filled: true)),
        if (folded.isNotEmpty)
          KeyedSubtree(
            key: const ValueKey('more'),
            // A folded item's own menu or panel, round the one it was picked
            // in: that closes as this one opens.
            child: CloudyAnchoredMenu(
              open: _opened != null,
              opens: false,
              expands: _opened != null,
              byFinger: _byFinger,
              onOpenChanged: (_) => _shut(),
              semanticLabel: _opens.name,
              items: _opens.rows,
              panel: _opens.panel,
              anchor: _IconPress(
                CloudyBarItem(
                  icon: CloudyIcons.more,
                  label: words.moreButtonTooltip,
                  onPressed: _opened == null ? null : _shut,
                  menu: _opened != null
                      ? null
                      : [
                          for (final (key, item) in folded)
                            CloudyMenuItem(
                              label: item.label,
                              icon: item.icon,
                              onPressed: !item.opens
                                  ? item.onPressed
                                  : item.acts
                                  ? () => _open(key)
                                  : null,
                            ),
                        ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The mark, the title over its meta line, and what stands at their end: the
/// press that brings the details down.
class _Middle extends StatefulWidget {
  const _Middle({
    required this.bar,
    required this.details,
    required this.round,
    required this.reach,
  });

  final CloudyTopBar bar;
  final _DetailsHandle details;

  /// The room its words keep where they are pressed.
  final EdgeInsetsGeometry round;

  /// How far the ground under a finger reaches past it.
  final EdgeInsetsDirectional reach;

  @override
  State<_Middle> createState() => _MiddleState();
}

class _MiddleState extends State<_Middle> {
  // Details that come later put a press round the name, which stays the same.
  final GlobalKey _row = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final _Middle(:bar, :details) = widget;
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final title = bar.title;
    final metaText = _metaText(bar);
    final metaWidget = _metaWidget(bar);
    final meta = bar.meta;
    final opens = bar.details != null;
    Widget? name;
    if (title != null) {
      name = CloudySwap(
        state: (title, _names(bar)),
        focus: false,
        inTurn: true,
        alignment: AlignmentDirectional.centerStart,
        child: CloudyOwnWay(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle(bar).copyWith(color: p.text),
        ),
      );
      if (bar.titleTag case final tag?) {
        name = CloudyHero(tag: tag, words: title, child: name);
      } else if (_names(bar)) {
        // The name of the thing the page grew out of: it travels when the row
        // says the same words.
        name = CloudyHero(tag: 'name', words: title, child: name);
      }
    }
    var second = metaText != null
        ? _MetaText(child: CloudyOwnWay(metaText))
        : metaWidget != null
        ? SizedBox(
            height: _metaHeight(scaler),
            child: OverflowBox(
              alignment: AlignmentDirectional.centerStart,
              minHeight: 0,
              maxHeight: _metaHeight(scaler) + 2 * _pillOver,
              child: _MetaText(child: _turned(metaWidget)!),
            ),
          )
        : null;
    final said = metaText ?? (metaWidget is Text ? metaWidget.data : null);
    if (second != null && said != null && _names(bar)) {
      second = CloudyHero(tag: 'note', words: said, child: second);
    }
    final named = Row(
      children: [
        CloudySettle(
          child: CloudySwap(
            inTurn: true,
            alignment: AlignmentDirectional.centerStart,
            child: bar.mark == null
                ? null
                : Padding(
                    padding: const EdgeInsetsDirectional.only(end: _beside),
                    child: bar.mark,
                  ),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name != null)
                CloudySettle(child: Semantics(header: true, child: name)),
              CloudySettle(
                anchor: AlignmentDirectional.topStart,
                child: CloudySwap(
                  inTurn: true,
                  alignment: AlignmentDirectional.topStart,
                  child: second,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final end = bar.end;
    final endWords = switch (end) {
      CloudyTag(:final label) => label,
      Text(:final data) => data,
      _ => null,
    };
    final endWord = end != null && endWords != null && _names(bar)
        ? CloudyHero(tag: 'value', words: endWords, child: _turned(end)!)
        : _turned(end);
    final row = KeyedSubtree(
      key: _row,
      child: Row(
        children: [
          Expanded(
            child: _NameAndEnd(
              // The heading of a tab is whole before a figure shows beside it;
              // the name of one thing is as long as somebody made it, and cuts.
              yields: !_names(bar),
              name: named,
              end: endWord,
            ),
          ),
          CloudySettle(
            anchor: AlignmentDirectional.centerEnd,
            child: CloudySwap(
              inTurn: true,
              alignment: AlignmentDirectional.centerEnd,
              child: !opens
                  ? null
                  : SizedBox(
                      width: _chevron,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: CustomPaint(
                          size: const Size.square(_arrow),
                          painter: _ChevronPainter(details, p.text4),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
    if (!opens) return row;
    return ListenableBuilder(
      listenable: details.open,
      builder: (context, child) => CloudyPressable(
        onPressed: details.toggle,
        semanticLabel: title ?? '',
        semanticValue: meta == null ? null : bar.spokenMeta ?? metaText,
        expanded: details.open.value,
        groundInset: EdgeInsetsDirectional.fromSTEB(
          -widget.reach.start,
          CloudySpace.cut,
          -widget.reach.end,
          CloudySpace.cut,
        ),
        // The name arrives from the row this page grew out of: it belongs to
        // the page, and to no press in it.
        child: CloudyOpenerScope(opener: null, child: child!),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CloudyControls.hit),
        child: Padding(padding: widget.round, child: row),
      ),
    );
  }
}

class _HeadData extends ContainerBoxParentData<RenderBox>;

/// The name, and what stands at the end of its line, which stands back where
/// there is no room for both. It comes and goes in place.
class _NameAndEnd extends StatefulWidget {
  const _NameAndEnd({
    required this.yields,
    required this.name,
    required this.end,
  });

  final bool yields;
  final Widget name;
  final Widget? end;

  @override
  State<_NameAndEnd> createState() => _NameAndEndState();
}

class _NameAndEndState extends State<_NameAndEnd>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _there = CloudyGlide(vsync: this)
    ..addListener(_onThere);
  late Widget? _shown = widget.end;

  @override
  void didUpdateWidget(_NameAndEnd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.end != null) _shown = widget.end;
  }

  void _onThere() {
    if (widget.end == null && _shown != null && !_there.moving) {
      setState(() => _shown = null);
    }
  }

  @override
  void dispose() {
    _there.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _NameAndEndBox(
    yields: widget.yields,
    leaving: widget.end == null,
    there: _there,
    context: context,
    direction: Directionality.of(context),
    children: [
      widget.name,
      if (_shown case final end?)
        CloudySettle(
          anchor: AlignmentDirectional.centerEnd,
          child: _MetaText(
            alignment: AlignmentDirectional.centerEnd,
            child: end,
          ),
        ),
    ],
  );
}

class _NameAndEndBox extends MultiChildRenderObjectWidget {
  const _NameAndEndBox({
    required this.yields,
    required this.leaving,
    required this.there,
    required this.context,
    required this.direction,
    required super.children,
  });

  final bool yields;
  final bool leaving;
  final CloudyGlide there;
  final BuildContext context;
  final TextDirection direction;

  @override
  _RenderNameAndEnd createRenderObject(BuildContext context) =>
      _RenderNameAndEnd(there, this.context)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderNameAndEnd object) =>
      object.take(this);
}

class _RenderNameAndEnd extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _HeadData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _HeadData> {
  _RenderNameAndEnd(this._there, this._context);

  /// How strongly the end shows.
  final CloudyGlide _there;
  final BuildContext _context;
  bool _yields = false;
  bool _leaving = false;
  TextDirection _direction = TextDirection.ltr;
  bool _both = false;
  bool _placed = false;

  /// The most the end takes from the name.
  static const double _mostEnd = 120;

  void take(_NameAndEndBox widget) {
    _yields = widget.yields;
    _leaving = widget.leaving;
    _direction = widget.direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeadData) child.parentData = _HeadData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _there.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _there.removeListener(markNeedsPaint);
    super.detach();
  }

  RenderBox get _name => firstChild!;
  RenderBox? get _end => childAfter(firstChild!);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _name.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _name.getMaxIntrinsicWidth(height) +
      (_leaving ? 0 : _end?.getMaxIntrinsicWidth(height) ?? 0);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _name.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _name.getMaxIntrinsicHeight(width);

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final end = _end;
    var taken = 0.0;
    _both = false;
    if (end != null) {
      end.layout(
        BoxConstraints(maxWidth: math.min(width, _mostEnd)),
        parentUsesSize: true,
      );
      taken = end.size.width + CloudySpace.inset;
      _both =
          !_leaving &&
          (!_yields ||
              _name.getMaxIntrinsicWidth(double.infinity) <= width - taken);
      if (!_both) taken = 0;
    }
    final there = _both ? 1.0 : 0.0;
    if (!_placed) {
      _there.hold(there);
    } else if (_there.goal != there) {
      _there.go(_context, there, moves: false);
    }
    _placed = true;
    _name.layout(
      BoxConstraints(maxWidth: math.max(0, width - taken)),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(
        width,
        math.max(_name.size.height, _both ? end?.size.height ?? 0 : 0),
      ),
    );
    final ltr = _direction == TextDirection.ltr;
    (_name.parentData! as _HeadData).offset = Offset(
      ltr ? 0 : size.width - _name.size.width,
      (size.height - _name.size.height) / 2,
    );
    if (end == null) return;
    (end.parentData! as _HeadData).offset = Offset(
      ltr ? size.width - end.size.width : 0,
      (size.height - end.size.height) / 2,
    );
  }

  Iterable<RenderBox> get _drawn => [_name, if (_both) ?_end];

  @override
  bool paintsChild(RenderBox child) =>
      identical(child, _name) || _both || _there.moving;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_name, offset + (_name.parentData! as _HeadData).offset);
    final end = _end;
    if (end == null) return;
    cloudyPaintFaded(
      context,
      offset + (end.parentData! as _HeadData).offset,
      end,
      cloudyApart(_there.value),
      (context, offset) => context.paintChild(end, offset),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _drawn) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as _HeadData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _drawn.forEach(visitor);
}

/// The room of the arrow that says a title can be pressed.
const double _chevron = _arrow + CloudySpace.nested;

/// The arrow turns over as the details come down.
class _ChevronPainter extends CustomPainter {
  _ChevronPainter(this.details, this.color) : super(repaint: details);

  final _DetailsHandle details;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(math.pi * details.value.clamp(0.0, 1.0))
      ..scale(size.width / 16, size.height / 16)
      ..translate(-8, -8);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final path in cloudyIconPaths(CloudyIcons.chevronDown)) {
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) =>
      oldDelegate.details != details || oldDelegate.color != color;
}

// MARK: the details

/// What a bar and its details share: whether they are open, and how far down
/// they are.
class _DetailsHandle extends ValueNotifier<double> {
  _DetailsHandle() : super(0);

  final ValueNotifier<bool> open = ValueNotifier(false);
  VoidCallback? _toggle;

  void toggle() => _toggle?.call();

  @override
  void dispose() {
    open.dispose();
    super.dispose();
  }
}

/// Lays [content] over the page under [child] while it is open.
class _Details extends StatefulWidget {
  const _Details({
    required this.handle,
    required this.content,
    required this.child,
  });

  final _DetailsHandle handle;
  final Widget? content;
  final Widget child;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  late final CloudyGlide _down = CloudyGlide(vsync: this)..addListener(_onDown);
  late final CloudyPanelBack _back = CloudyPanelBack(_close);
  bool _open = false;

  // What leaves while the app has already taken the details away.
  Widget? _content;

  @override
  void initState() {
    super.initState();
    widget.handle._toggle = _toggle;
    _content = widget.content;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _back.sync();
  }

  @override
  void didUpdateWidget(_Details oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.content != null) {
      _content = widget.content;
    } else if (_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
  }

  @override
  void dispose() {
    _back.release();
    _down.dispose();
    super.dispose();
  }

  void _toggle() => _open ? _close() : _show();

  void _show() {
    if (_open || widget.content == null) return;
    setState(() => _open = true);
    widget.handle.open.value = true;
    if (!_portal.isShowing) _portal.show();
    _back.hold(context);
    _down.go(context, 1, moves: false);
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    widget.handle.open.value = false;
    _back.release();
    _down.go(context, 0, moves: false);
  }

  void _onDown() {
    widget.handle.value = _down.value;
    if (!_open && !_down.moving && _portal.isShowing) _portal.hide();
  }

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo info) {
    final p = CloudyTokens.of(context).palette;
    final at = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final safe = MediaQuery.paddingOf(context).bottom;
    return Positioned.fill(
      child: IgnorePointer(
        // On its way out it is no longer in the way of what lies under it.
        ignoring: !_open,
        child: CustomPaint(
          painter: CloudyHeadDim(widget.handle, p.backdrop, head: at),
          child: Stack(
            children: [
              Positioned.fill(
                top: at.bottom,
                child: Semantics(
                  label: MaterialLocalizations.of(context)
                      .modalBarrierDismissLabel,
                  onTap: _close,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _close,
                  ),
                ),
              ),
              Positioned(
                left: at.left,
                top: at.bottom,
                width: at.width,
                bottom: safe + CloudySpace.edge,
                child: CloudyHeadDetails(
                  shown: widget.handle,
                  palette: p,
                  still: cloudyReduceMotion(context),
                  child: _back.inside(
                    Material(
                      type: MaterialType.transparency,
                      textStyle: CloudyType.reading.copyWith(color: p.text),
                      child: CloudyGround(
                        tone: CloudyTone.plain,
                        child: MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          removeBottom: true,
                          child: SingleChildScrollView(
                            primary: false,
                            padding: const EdgeInsets.fromLTRB(
                              CloudySpace.edge,
                              0,
                              CloudySpace.edge,
                              CloudySpace.edge,
                            ),
                            child: _content,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: {if (_open) DismissIntent: _CloseDetails(this)},
    child: OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: _back.inside(widget.child, active: _open),
    ),
  );
}

class _CloseDetails extends DismissAction {
  _CloseDetails(this.details);

  final _DetailsState details;

  @override
  void invoke(DismissIntent intent) => details._close();
}
