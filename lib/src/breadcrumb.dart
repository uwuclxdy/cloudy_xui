// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyBreadcrumb: the breadcrumb (components.css "---- Breadcrumb ----",
// references/components.md "Breadcrumb"). One row at --t-2 on the body's 1.55
// line, items 8px apart: every earlier item is a link in text-3 that turns
// text under the pointer over --dur-tint, the current page is text with no
// hover, and between each pair the family draws the `›` glyph on text-4, out
// of the semantics tree (the web's `.breadcrumb-sep::before { content: '\203A'
// / '' }`). A touch platform keeps the trail at its line, and a finger
// reaches each link through the touch floor around it. The trail is the
// web's `<nav class="breadcrumb" aria-label="Breadcrumb">`: one navigation
// landmark, each crumb its own node under it.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart' show SemanticsRole;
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
    this.semanticLabel = 'Breadcrumb',
  }) : assert(items.length > 0, 'CloudyBreadcrumb: items is empty'),
       assert(
         semanticLabel.length > 0,
         'CloudyBreadcrumb: semanticLabel names the landmark and is never '
         'empty',
       );

  /// The trail, outermost first; the last is the current page.
  final List<String> items;

  /// Invoked with the index of an earlier item on a tap or Enter.
  final ValueChanged<int> onSelected;

  /// The trail's accessible name: the web's `aria-label` on its `<nav>`
  /// landmark. Never empty: a page holding a second navigation landmark
  /// needs every one named.
  final String semanticLabel;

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

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final line =
        MediaQuery.textScalerOf(context).scale(_style.fontSize!) *
        _style.height!;
    final last = widget.items.length - 1;
    // The trail is a navigation landmark; each crumb keeps its own node, so
    // no crumb's name merges into the landmark's.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: widget.semanticLabel,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: CloudySpace.s2,
        children: [
          for (var i = 0; i <= last; i++) ...[
            if (i > 0)
              // The separator's own line box, the 18.6px the web's `::before`
              // lays out, whatever line a face rounds its glyph to. It takes
              // no pointer, so a short crumb's touch ring reaches across it.
              SizedBox(
                height: line,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Text('›', style: _style.copyWith(color: p.text4)),
                  ),
                ),
              ),
            if (i == last)
              // `.breadcrumb-item.current { cursor: default }`.
              MouseRegion(
                cursor: SystemMouseCursors.basic,
                child: _box(i, line, color: p.text),
              )
            else
              CloudySmallTargets(
                child: CloudyPress(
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
                        keyline: p.bg,
                        child: _box(
                          i,
                          line,
                          color: cloudyBreadcrumbItemColor(
                            p,
                            current: false,
                            hovered: hovered,
                          ),
                        ),
                      ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _box(int i, double height, {required Color color}) {
    return Container(
      key: ValueKey('cloudyBreadcrumbItem$i'),
      height: height,
      alignment: Alignment.center,
      child: AnimatedDefaultTextStylePreserved(
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        style: _style.copyWith(color: color),
        child: Text(widget.items[i], maxLines: 1, softWrap: false),
      ),
    );
  }
}
