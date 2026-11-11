// The gallery's shared frame: the app-level theme switch every route reads,
// and the page every gallery screen is built on, a CloudyScaffold whose top
// bar goes back and flips the theme over one eagerly built scroll column.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The gallery's brightness and the switch that flips it, above the
/// navigator, so every page and every route over one follows it.
class GalleryTheme extends InheritedWidget {
  /// Constructs the theme switch.
  const GalleryTheme({
    required this.dark,
    required this.onToggle,
    required super.child,
    super.key,
  });

  /// Whether the gallery runs dark.
  final bool dark;

  /// Flips the gallery between dark and light.
  final VoidCallback onToggle;

  /// The nearest switch; the caller rebuilds when it flips.
  static GalleryTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GalleryTheme>()!;

  @override
  bool updateShouldNotify(GalleryTheme oldWidget) =>
      dark != oldWidget.dark || onToggle != oldWidget.onToggle;
}

/// One gallery screen: the top bar (back, title, a menu when the page has a
/// drawer, the theme switch, an optional CTA), an optional tab bar, an
/// optional start drawer, and [children] in one scroll column, every child
/// built when the page opens.
class GalleryPage extends StatefulWidget {
  /// Constructs the page.
  const GalleryPage({
    required this.title,
    required this.children,
    super.key,
    this.subtitle,
    this.cta,
    this.back = true,
    this.themeAction = true,
    this.sky = false,
    this.tabBar,
    this.drawer,
  });

  /// The top bar's title.
  final String title;

  /// The top bar's second line.
  final String? subtitle;

  /// The top bar's filled action.
  final CloudyBarItem? cta;

  /// Whether the top bar shows back.
  final bool back;

  /// Whether the top bar carries the theme switch.
  final bool themeAction;

  /// Whether the page ground carries the sky light.
  final bool sky;

  /// The tab bar floating over the page's bottom edge.
  final CloudyTabBar? tabBar;

  /// The start drawer's column (a nav rail of sections nothing else on the
  /// page reaches), opened by the top bar's menu; the page shows no other
  /// side column, as one screen carries one navigation set.
  final Widget? drawer;

  /// The page content, top to bottom.
  final List<Widget> children;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  final ScrollController _scroll = ScrollController();

  /// The body, under the scaffold, whose context reaches the drawer.
  final GlobalKey _body = GlobalKey();

  /// The top bar, under which the Menu button's focus node is found.
  final GlobalKey _bar = GlobalKey();

  static const String _menuLabel = 'Menu';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The drawn Menu button's focus node; null under Apple's bar, which draws
  /// no Flutter button. `CloudyBarItem` takes no focus node, so it is found
  /// under the bar: the `CloudyButton` named Menu, then its own `Focus`.
  FocusNode? _menuFocus() {
    Element? button;
    void findButton(Element element) {
      if (button != null) return;
      final widget = element.widget;
      if (widget is CloudyButton && widget.semanticLabel == _menuLabel) {
        button = element;
        return;
      }
      element.visitChildren(findButton);
    }

    FocusNode? node;
    void findFocus(Element element) {
      if (node != null) return;
      final widget = element.widget;
      if (widget is Focus && widget.focusNode != null) {
        node = widget.focusNode;
        return;
      }
      element.visitChildren(findFocus);
    }

    _bar.currentContext?.visitChildElements(findButton);
    button?.visitChildren(findFocus);
    return node;
  }

  /// The drawer has closed (it unmounts its column once shut): focus goes
  /// back to the Menu that opened it, as the web drawer hands it back to its
  /// hamburger, once the frame has dropped the drawer's own focus.
  void _drawerClosed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      _menuFocus()?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = GalleryTheme.of(context);
    final p = CloudyTokens.of(context).palette;
    final drawer = widget.drawer;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return DrawerTheme(
      // The theme sets no drawer scrim, so Material's `Colors.black54` would
      // show.
      data: DrawerTheme.of(context).copyWith(scrimColor: p.backdrop),
      child: CloudyScaffold(
        topBar: CloudyTopBar(
          key: _bar,
          title: widget.title,
          subtitle: widget.subtitle,
          onBack: widget.back ? () => Navigator.maybePop(context) : null,
          actions: [
            // The bar's start holds only back, so the menu leads the actions.
            if (drawer != null)
              CloudyBarItem(
                icon: CloudyIcons.menu,
                label: _menuLabel,
                onPressed: () =>
                    Scaffold.of(_body.currentContext!).openDrawer(),
              ),
            if (widget.themeAction)
              CloudyBarItem(
                icon: theme.dark ? CloudyIcons.sun : CloudyIcons.moon,
                label: theme.dark ? 'Light theme' : 'Dark theme',
                onPressed: theme.onToggle,
              ),
          ],
          cta: widget.cta,
        ),
        tabBar: widget.tabBar,
        drawer: drawer == null
            ? null
            // `.sidebar` as the drawer: 252px on its own surface, floating
            // on `--elev-float` over the backdrop.
            : DecoratedBox(
                decoration: BoxDecoration(boxShadow: p.elevFloat),
                child: Drawer(
                  width: 252,
                  backgroundColor: p.surface1,
                  shape: const RoundedRectangleBorder(),
                  // The start drawer keeps the OS inset on its outer edge,
                  // which is the right one in a right-to-left page.
                  child: SafeArea(
                    left: !rtl,
                    right: rtl,
                    child: _OnUnmount(onUnmount: _drawerClosed, child: drawer),
                  ),
                ),
              ),
        body: _PageBody(
          key: _body,
          controller: _scroll,
          sky: widget.sky,
          children: widget.children,
        ),
      ),
    );
  }
}

/// [child], calling [onUnmount] when it leaves the tree.
class _OnUnmount extends StatefulWidget {
  const _OnUnmount({required this.onUnmount, required this.child});

  final VoidCallback onUnmount;
  final Widget child;

  @override
  State<_OnUnmount> createState() => _OnUnmountState();
}

class _OnUnmountState extends State<_OnUnmount> {
  @override
  void dispose() {
    widget.onUnmount();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The page under the bars. The scroll column's viewport starts under the
/// top bar, so a row scrolled into view lands below the bar where it takes a
/// tap, and paints past its top edge, so the content still passes under the
/// bar.
class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.controller,
    required this.sky,
    required this.children,
    super.key,
  });

  final ScrollController controller;
  final bool sky;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final scroll = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: true,
      removeLeft: true,
      removeRight: true,
      child: SingleChildScrollView(
        controller: controller,
        clipBehavior: Clip.none,
        padding: EdgeInsets.fromLTRB(
          CloudySpace.s5 + inset.left,
          CloudySpace.s5,
          CloudySpace.s5 + inset.right,
          CloudySpace.s10 + inset.bottom,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: CloudyLayout.pageW),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: CloudySpace.s8,
              children: children,
            ),
          ),
        ),
      ),
    );
    final framed = Padding(
      padding: EdgeInsets.only(top: inset.top),
      child: scroll,
    );
    return sky ? CloudySky(controller: controller, child: framed) : framed;
  }
}

/// A titled run of a page: the tracked label, an optional lede, then the
/// content.
class GallerySection extends StatelessWidget {
  /// Constructs the section.
  const GallerySection({
    required this.title,
    required this.children,
    super.key,
    this.lede,
  });

  /// The section's label, sentence case as authored.
  final String title;

  /// One line under the label.
  final String? lede;

  /// The section's content.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final lede = this.lede;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s3,
      children: [
        CloudyLabel(title),
        if (lede != null)
          Text(lede, style: CloudyType.sm.copyWith(color: p.text3)),
        ...children,
      ],
    );
  }
}

/// [children] (the tiles, in reading order) in equal columns, as many as fit
/// at [minWidth] each, every tile stretched to its row's tallest, as the
/// web's grid stretches its items. A tile is laid out at its own height, then
/// at least at its row's, and never asked for an intrinsic size, which a
/// `LayoutBuilder` inside a tile (a select, a progress bar, a table) cannot
/// give.
class GalleryGrid extends MultiChildRenderObjectWidget {
  /// Constructs the grid.
  const GalleryGrid({
    required this.minWidth,
    required super.children,
    super.key,
  });

  /// The narrowest a column may get.
  final double minWidth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGalleryGrid(minWidth, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderGalleryGrid)
      ..minWidth = minWidth
      ..textDirection = Directionality.of(context);
  }
}

class _GridParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderGalleryGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridParentData> {
  _RenderGalleryGrid(this._minWidth, this._textDirection);

  static const double _gap = CloudySpace.s3;

  double _minWidth;
  set minWidth(double value) {
    if (value == _minWidth) return;
    _minWidth = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridParentData) {
      child.parentData = _GridParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final tiles = <RenderBox>[];
    for (var child = firstChild; child != null; child = childAfter(child)) {
      tiles.add(child);
    }
    if (tiles.isEmpty) {
      size = constraints.constrain(Size(width, 0));
      return;
    }
    final columns = ((width + _gap) / (_minWidth + _gap)).floor().clamp(
      1,
      tiles.length,
    );
    final tile = (width - _gap * (columns - 1)) / columns;
    var y = 0.0;
    for (var start = 0; start < tiles.length; start += columns) {
      final row = tiles.sublist(start, math.min(start + columns, tiles.length));
      var height = 0.0;
      for (final child in row) {
        child.layout(
          BoxConstraints.tightFor(width: tile),
          parentUsesSize: true,
        );
        height = math.max(height, child.size.height);
      }
      // A floor, not a tight height: a tight box is a relayout boundary, and
      // a tile growing later would never reach the row.
      final stretched = BoxConstraints(
        minWidth: tile,
        maxWidth: tile,
        minHeight: height,
      );
      for (final (i, child) in row.indexed) {
        child.layout(stretched, parentUsesSize: true);
        final x = i * (tile + _gap);
        (child.parentData! as _GridParentData).offset = Offset(
          _textDirection == TextDirection.rtl ? width - tile - x : x,
          y,
        );
      }
      y += row.map((child) => child.size.height).reduce(math.max) + _gap;
    }
    size = constraints.constrain(Size(width, y - _gap));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A card's title line, with an optional second line under it.
class GalleryCardHead extends StatelessWidget {
  /// Constructs the head.
  const GalleryCardHead(this.title, {super.key, this.detail});

  /// The card's title.
  final String title;

  /// The line under it.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final detail = this.detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: CloudySpace.s1,
      children: [
        Text(
          title,
          style: CloudyType.md.copyWith(
            fontWeight: CloudyType.w600,
            color: p.text,
          ),
        ),
        if (detail != null)
          Text(detail, style: CloudyType.sm.copyWith(color: p.text3)),
      ],
    );
  }
}

/// A person's initials for an avatar disc: the first letter of the first and
/// last word of [name], uppercased.
String galleryInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return '';
  final initials = words.length > 1 && words.last.isNotEmpty
      ? '${words.first[0]}${words.last[0]}'
      : words.first[0];
  return initials.toUpperCase();
}
