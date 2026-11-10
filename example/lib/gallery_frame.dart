// The gallery's shared frame: the app-level theme switch every route reads,
// and the page every gallery screen is built on, a CloudyScaffold whose top
// bar goes back and flips the theme over one eagerly built scroll column.
import 'package:cloudy_xui/cloudy_xui.dart';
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

/// One gallery screen: the top bar (back, title, the theme switch, an
/// optional CTA), an optional tab bar, and [children] in one scroll column,
/// every child built when the page opens.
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
    this.side,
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

  /// A column at the page's start edge beside the scroll column, at the
  /// full height under the top bar (a nav rail).
  final Widget? side;

  /// The page content, top to bottom.
  final List<Widget> children;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = GalleryTheme.of(context);
    return CloudyScaffold(
      topBar: CloudyTopBar(
        title: widget.title,
        subtitle: widget.subtitle,
        onBack: widget.back ? () => Navigator.maybePop(context) : null,
        actions: [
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
      body: _PageBody(
        controller: _scroll,
        sky: widget.sky,
        side: widget.side,
        children: widget.children,
      ),
    );
  }
}

/// The page under the bars. The scroll column's viewport starts under the
/// top bar, so a row scrolled into view lands below the bar where it takes a
/// tap, and paints past its top edge, so the content still passes under the
/// bar.
class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.controller,
    required this.sky,
    required this.side,
    required this.children,
  });

  final ScrollController controller;
  final bool sky;
  final Widget? side;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final side = this.side;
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
          CloudySpace.s5 + (side == null ? inset.left : 0),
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
      child: side == null
          ? scroll
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: inset.left,
                    bottom: inset.bottom,
                  ),
                  child: side,
                ),
                Expanded(child: scroll),
              ],
            ),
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

/// [children] in equal columns, as many as fit at [minWidth] each.
class GalleryGrid extends StatelessWidget {
  /// Constructs the grid.
  const GalleryGrid({
    required this.minWidth,
    required this.children,
    super.key,
  });

  /// The narrowest a column may get.
  final double minWidth;

  /// The tiles, in reading order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = CloudySpace.s3;
        final width = constraints.maxWidth;
        final columns = ((width + gap) / (minWidth + gap)).floor().clamp(
          1,
          children.length,
        );
        final tile = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: tile, child: child),
          ],
        );
      },
    );
  }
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
