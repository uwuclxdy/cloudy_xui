// CloudyBreadcrumb: the breadcrumb (components.css "---- Breadcrumb ----",
// references/components.md "Breadcrumb"). One row at --t-2 on the body's 1.55
// line, items 8px apart: every earlier item is a link in text-3 that turns
// text under the pointer over --dur-tint, the current page is text with no
// hover, and between each pair the family draws the `›` glyph on text-4, out
// of the semantics tree (the web's `.breadcrumb-sep::before { content: '\203A'
// / '' }`). The coarse block floors every item at 44 and centres its label.
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A breadcrumb item's colour: `.breadcrumb-item` text-3, `:hover` text,
/// `.current` text (it has no hover state).
Color cloudyBreadcrumbItemColor(
  CloudyPalette p, {
  required bool current,
  required bool hovered,
}) => current || hovered ? p.text : p.text3;

/// One widget for the breadcrumb trail. The last item is the current page;
/// every earlier one is a link reporting its index.
///
/// ```dart
/// CloudyBreadcrumb(
///   items: const ['Projects', 'api-service', 'Deployments'],
///   onSelected: (i) => router.go(trail[i]),
/// )
/// ```
class CloudyBreadcrumb extends StatefulWidget {
  /// Constructs a [CloudyBreadcrumb].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBreadcrumb({
    required this.items,
    required this.onSelected,
    super.key,
  }) : assert(items.length > 0, 'CloudyBreadcrumb: items is empty');

  /// The trail, outermost first; the last is the current page.
  final List<String> items;

  /// Invoked with the index of an earlier item on a tap, Enter, or Space.
  final ValueChanged<int> onSelected;

  @override
  State<CloudyBreadcrumb> createState() => _CloudyBreadcrumbState();
}

class _CloudyBreadcrumbState extends State<CloudyBreadcrumb> {
  // `.breadcrumb { font-size: var(--t-2) }` on the body's 1.55 line.
  static final TextStyle _style = CloudyType.sm.copyWith(height: 1.55);

  late List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
  }

  @override
  void didUpdateWidget(covariant CloudyBreadcrumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final line =
        MediaQuery.textScalerOf(context).scale(_style.fontSize!) *
        _style.height!;
    final height = _coarse(context) && line < CloudyControls.minTarget
        ? CloudyControls.minTarget
        : line;
    final last = widget.items.length - 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.s2,
      children: [
        for (var i = 0; i <= last; i++) ...[
          if (i > 0)
            // The separator's own line box, the 18.6px the web's `::before`
            // lays out, whatever line a face rounds its glyph to.
            SizedBox(
              height: line,
              child: ExcludeSemantics(
                child: Text('›', style: _style.copyWith(color: p.text4)),
              ),
            ),
          if (i == last)
            _box(i, height, color: p.text, focused: false, bg: p.bg)
          else
            CloudyPress(
              onPressed: () => widget.onSelected(i),
              focusNode: _focusNodes[i],
              // No jelly press: the web's press block names `.btn` and
              // `.tab-box`.
              squash: false,
              button: false,
              link: true,
              semanticLabel: widget.items[i],
              builder:
                  (
                    context, {
                    required hovered,
                    required pressed,
                    required focused,
                  }) => cloudyFocusRing(
                    focused: focused,
                    accent: p.accent,
                    radius: 0,
                    child: _box(
                      i,
                      height,
                      color: cloudyBreadcrumbItemColor(
                        p,
                        current: false,
                        hovered: hovered,
                      ),
                      focused: focused,
                      bg: p.bg,
                    ),
                  ),
            ),
        ],
      ],
    );
  }

  Widget _box(
    int i,
    double height, {
    required Color color,
    required bool focused,
    required Color bg,
  }) {
    return Container(
      key: ValueKey('cloudyBreadcrumbItem$i'),
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // The focus keyline: the web's `box-shadow: 0 0 0 1px var(--bg)`.
        boxShadow: focused ? [BoxShadow(color: bg, spreadRadius: 1)] : null,
      ),
      child: AnimatedDefaultTextStyle(
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        style: _style.copyWith(color: color),
        child: Text(widget.items[i], maxLines: 1, softWrap: false),
      ),
    );
  }
}
