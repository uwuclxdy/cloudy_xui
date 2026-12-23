// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPagination: the pager (components.css "---- Pagination ----",
// components.md §Table patterns, ui.js `initTables` paging). A count line
// (`1-5 of 12 services`, 400 12px/1.4 tabular in text3) and a strip of
// `.btn .btn-icon .btn-sm`: prev, every page, next. The current page wears
// the outlined-primary pair (`.pagination .btn[aria-current="page"]`); prev
// and next disable at the ends and never hide, so the strip never reflows.
// One line when both fit, the count on the start edge and the strip on the
// end; otherwise the count wraps above and the strip scrolls inside itself,
// under the scroll-edge fade. The app owns the page.
import 'dart:math' as math;

import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the pager.
///
/// ```dart
/// CloudyPagination(
///   page: page,
///   pageSize: 5,
///   total: services.length,
///   noun: 'services',
///   onPageChanged: (next) => setState(() => page = next),
/// )
/// ```
class CloudyPagination extends StatelessWidget {
  /// Constructs a [CloudyPagination].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPagination({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.noun,
    required this.onPageChanged,
    super.key,
    this.semanticLabel,
  }) : assert(pageSize > 0, 'CloudyPagination: pageSize is at least 1'),
       assert(total >= 0, 'CloudyPagination: total is never negative'),
       assert(
         semanticLabel == null || semanticLabel.length > 0,
         'CloudyPagination: semanticLabel names the landmark and is never '
         'empty',
       );

  /// The current page, 1-based like the web's `data-page`.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// Rows across every page.
  final int total;

  /// What a row is, plural: the count line's last word (`services`).
  final String noun;

  /// Reports the page a button asks for.
  final ValueChanged<int> onPageChanged;

  /// The pager's accessible name (the web's `aria-label` on the nav), which
  /// makes it a navigation landmark; null, no landmark. Never empty.
  final String? semanticLabel;

  /// Every page, at least one so an empty table still shows its page.
  int get pageCount => math.max(1, (total / pageSize).ceil());

  /// The count line: the slice this page shows.
  String get countLine {
    if (total == 0) return '0 of 0 $noun';
    final first = (page - 1) * pageSize + 1;
    final last = math.min(page * pageSize, total);
    return '$first-$last of $total $noun';
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final count = pageCount;
    // A phone's strip holds each button's whole touch ring: a scroll view's
    // viewport clips its children's semantics rects to its own extent, so a
    // 36 button would read 36 to a screen reader rather than the 48 (44)
    // ring the router gives it. The strip's height grows to the ring; the
    // buttons keep their size.
    final ring = switch (Theme.of(context).platform) {
      TargetPlatform.android => kMinInteractiveDimension,
      TargetPlatform.iOS => CloudyControls.minTarget,
      _ => 0.0,
    };
    final pad = ring == 0 ? 0.0 : (ring - CloudyControls.md) / 2;
    // On iOS 26+ every button in the strip is Apple's: prev and next at its
    // `.medium`, the current page the fill tier and selected for VoiceOver, the
    // rest primary. `.pagination-pages` wears the scroll-edge fade; the count
    // stays outside the mask.
    final strip = CloudyNativeSwitchover(
      builder: (context, {required native}) => CloudyScrollFade(
        axis: Axis.horizontal,
        child: SingleChildScrollView(
          key: const ValueKey('cloudyPaginationStrip'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: ring),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: CloudySpace.s2,
              children: [
                CloudyButton(
                  key: const ValueKey('cloudyPagePrev'),
                  size: native ? CloudyButtonSize.md : CloudyButtonSize.sm,
                  icon: CloudyIcons.chevronLeft,
                  semanticLabel: 'Previous page',
                  onPressed: page > 1 ? () => onPageChanged(page - 1) : null,
                ),
                for (var n = 1; n <= count; n++)
                  if (native)
                    CloudySelectableButton(
                      key: ValueKey(('cloudyPage', n)),
                      selected: n == page,
                      label: '$n',
                      semanticLabel: 'Page $n',
                      variant: n == page
                          ? CloudyButtonVariant.fill
                          : CloudyButtonVariant.primary,
                      onPressed: () => onPageChanged(n),
                    )
                  else
                    _PageButton(
                      key: ValueKey(('cloudyPage', n)),
                      page: n,
                      current: n == page,
                      onPressed: () => onPageChanged(n),
                    ),
                CloudyButton(
                  key: const ValueKey('cloudyPageNext'),
                  size: native ? CloudyButtonSize.md : CloudyButtonSize.sm,
                  icon: CloudyIcons.chevronRight,
                  semanticLabel: 'Next page',
                  onPressed: page < count
                      ? () => onPageChanged(page + 1)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = _PagerRow(
      children: [
        Text(
          countLine,
          key: const ValueKey('cloudyPaginationCount'),
          style: CloudyType.sm.copyWith(
            height: 1.4,
            fontFeatures: CloudyType.tnum,
            color: p.text3,
          ),
        ),
        strip,
      ],
    );
    final label = semanticLabel;
    // The web's `<nav class="pagination" aria-label>`: a navigation landmark
    // whose name is the label alone, the count line its own node under it.
    // A labelled node carries the ambient text direction, which orders the
    // row's nodes; an unlabelled pager gets a node that carries it.
    return label == null
        ? CloudyReadingOrder(child: row)
        : Semantics(
            container: true,
            explicitChildNodes: true,
            role: SemanticsRole.navigation,
            label: label,
            child: row,
          );
  }
}

/// A page number in a `.btn .btn-icon .btn-sm` box: the icon button's
/// costume, or the outlined-primary pair on the current page (which outranks
/// the hover on the web, so the current page holds it under the pointer).
class _PageButton extends StatefulWidget {
  /// Constructs the page button.
  // ignore: unnecessary_type_name_in_constructor
  const _PageButton({
    required this.page,
    required this.current,
    required this.onPressed,
    super.key,
  });

  final int page;
  final bool current;
  final VoidCallback onPressed;

  @override
  State<_PageButton> createState() => _PageButtonState();
}

class _PageButtonState extends State<_PageButton> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  // The coarse block draws `.btn` and `.btn-icon` at --ctl on both axes.
  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  CloudyButtonColors _current(CloudyPalette p) => (
    fill: p.accentQuiet,
    label: CloudyMix.accentLabel(p),
    border: p.accentLine,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final brightness = Theme.of(context).brightness;
    final coarse = _coarse(context);
    final numberStyle = CloudyType.sm.copyWith(
      fontWeight: CloudyType.w500,
      height: 1.2,
    );
    // On a phone the square grows to the number's line at this text scale,
    // its 1px edges inside: `A text scale that needs more grows them`.
    final line =
        MediaQuery.textScalerOf(context).scale(numberStyle.fontSize!) *
        numberStyle.height!;
    final height = coarse
        ? math.max(CloudyControls.md, line + 2)
        : CloudyControls.sm;
    final width = coarse ? height : CloudyControls.md;
    // Drawn under the 44 floor on a phone: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyPress(
        onPressed: widget.onPressed,
        focusNode: _focusNode,
        semanticLabel: 'Page ${widget.page}',
        selected: widget.current,
        // `.pagination .btn[aria-current="page"] { cursor: default }`.
        cursor: widget.current
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        builder:
            (context, {required hovered, required pressed, required focused}) {
              final colors = widget.current
                  ? _current(p)
                  : cloudyButtonColors(
                      p,
                      CloudyButtonAppearance.icon,
                      brightness: brightness,
                      hovered: hovered,
                      pressed: pressed,
                      disabled: false,
                    );
              return cloudyButtonFrame(
                p: p,
                colors: colors,
                focused: focused,
                height: height,
                // `.btn-icon { width: var(--ctl) }`: the square, grown with
                // its number on a phone.
                width: width,
                // `.btn`'s `color` transition, as the button family's.
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: colors.label),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, color, _) => Center(
                    child: Text(
                      '${widget.page}',
                      maxLines: 1,
                      softWrap: false,
                      style: numberStyle.copyWith(color: color ?? colors.label),
                    ),
                  ),
                ),
              );
            },
      ),
    );
  }
}

/// `.pagination`: a wrapping row of the count line and the strip,
/// `justify-content: space-between`, `gap: 12px`. Both fit: one line, the
/// count on the start edge, the strip on the end, centred on each other.
/// Not: the count takes its own line and the strip the next, shrunk to the
/// row's width so it scrolls inside itself (an `overflow-x: auto` flex item
/// shrinks below its content).
class _PagerRow extends MultiChildRenderObjectWidget {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  const _PagerRow({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPagerRow(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderPagerRow renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _PagerRowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderPagerRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PagerRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PagerRowParentData> {
  /// Constructs the render row.
  // ignore: unnecessary_type_name_in_constructor
  _RenderPagerRow(this._textDirection);

  static const double _gap = CloudySpace.s3;

  TextDirection _textDirection;

  /// Which edge is the start.
  TextDirection get textDirection => _textDirection;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PagerRowParentData) {
      child.parentData = _PagerRowParentData();
    }
  }

  RenderBox get _count => firstChild!;
  RenderBox get _strip => lastChild!;

  // The strip scrolls inside whatever width the row hands it (performLayout
  // takes any width under its natural one), so only the count line's
  // longest word bounds how narrow the pager can go.
  @override
  double computeMinIntrinsicWidth(double height) =>
      _count.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _count.getMaxIntrinsicWidth(height) +
      _gap +
      _strip.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _fits(width)
      ? math.max(
          _count.getMinIntrinsicHeight(width),
          _strip.getMinIntrinsicHeight(width),
        )
      : _count.getMinIntrinsicHeight(width) +
            _gap +
            _strip.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  bool _fits(double width) =>
      computeMaxIntrinsicWidth(double.infinity) <= width;

  @override
  void performLayout() {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final loose = BoxConstraints(maxWidth: width);
    _count.layout(loose, parentUsesSize: true);
    final stripWidth = math.min(
      _strip.getMaxIntrinsicWidth(double.infinity),
      width,
    );
    _strip.layout(
      BoxConstraints.tightFor(width: stripWidth),
      parentUsesSize: true,
    );
    final rtl = _textDirection == TextDirection.rtl;
    double start(RenderBox box) => rtl ? width - box.size.width : 0;
    double end(RenderBox box) => rtl ? 0 : width - box.size.width;
    final count = _count.parentData! as _PagerRowParentData;
    final strip = _strip.parentData! as _PagerRowParentData;
    if (_fits(width)) {
      final line = math.max(_count.size.height, _strip.size.height);
      count.offset = Offset(start(_count), (line - _count.size.height) / 2);
      strip.offset = Offset(end(_strip), (line - _strip.size.height) / 2);
      size = constraints.constrain(Size(width, line));
      return;
    }
    count.offset = Offset(start(_count), 0);
    strip.offset = Offset(start(_strip), _count.size.height + _gap);
    size = constraints.constrain(
      Size(width, _count.size.height + _gap + _strip.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
