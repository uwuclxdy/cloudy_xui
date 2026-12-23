// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFilterBar: the filter bar (components.css "---- Filter bar ----",
// components.md §Table patterns). A wrapping row, gap 8, items centred on
// their line: the search field (the shipped input with its leading search
// glyph, `flex: 1 1 220px` capped at 320) and the active filters as removable
// `.tag-info` chips with a dot. A chip pops in (`chip-in`) and rides the
// `.closing` costume out (`chip-out`, the 0.6x exit) before it leaves; the bar
// diffs [CloudyFilterBar.filters], so a removal from anywhere animates the
// same. Given the options, a picker sits after the search and before the
// chips (`.filter-menu-wrap`): the `.btn-secondary .btn-sm` filter-glyph
// button opening a CloudyMenu of checkbox rows, one per option, ticked as the
// chips read, so the two never drift; a tick adds, an untick removes, and the
// menu stays open (on iOS 26+ it is Apple's menu). The app owns the filters
// and the query.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/input.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// One active filter: its identity (what the bar diffs on) and its noun
/// fragment, the chip's text.
@immutable
class CloudyFilter {
  /// Constructs a [CloudyFilter].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyFilter({required this.id, required this.label});

  /// The filter's identity across rebuilds.
  final Object id;

  /// The chip text: a noun fragment (`live`, `us-east-1`).
  final String label;

  @override
  bool operator ==(Object other) =>
      other is CloudyFilter && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);

  @override
  String toString() => 'CloudyFilter($id, $label)';
}

/// One widget for the filter bar.
///
/// ```dart
/// CloudyFilterBar(
///   filters: [for (final s in statuses) CloudyFilter(id: s, label: s)],
///   onRemove: (f) => setState(() => statuses.remove(f.id)),
///   onSearchChanged: (q) => setState(() => query = q),
///   searchPlaceholder: 'search services',
///   searchLabel: 'Search services',
/// )
/// ```
///
/// Given [options], the bar carries the picker, so a filter can be added
/// back as well as removed:
///
/// ```dart
/// CloudyFilterBar(
///   filters: active,
///   options: allStatuses,
///   onAdd: (f) => setState(() => active.add(f)),
///   onRemove: (f) => setState(() => active.remove(f)),
///   pickerLabel: 'Status',
/// )
/// ```
class CloudyFilterBar extends StatefulWidget {
  /// Constructs a [CloudyFilterBar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyFilterBar({
    required this.filters,
    required this.onRemove,
    super.key,
    this.searchController,
    this.onSearchChanged,
    this.searchPlaceholder,
    this.searchLabel = 'Search',
    this.options,
    this.onAdd,
    this.pickerLabel = 'Filters',
  }) : assert(
         options == null || onAdd != null,
         'CloudyFilterBar: a picker adds through onAdd',
       );

  /// The active filters, in chip order: the picker's ticked rows.
  final List<CloudyFilter> filters;

  /// Reports the filter whose chip was removed, or whose picker row was
  /// unticked; the app drops it from [filters], and the chip plays its exit.
  final ValueChanged<CloudyFilter> onRemove;

  /// Every filter the picker offers, one checkbox row each, in row order.
  /// Null shows no picker.
  final List<CloudyFilter>? options;

  /// Reports the option whose picker row was ticked; the app adds it to
  /// [filters], and its chip pops in. The picker needs it.
  final ValueChanged<CloudyFilter>? onAdd;

  /// The picker button's label on every platform, and the drawn picker's
  /// accessible name; Apple's menu, the picker on iOS 26+, is sent no name.
  final String pickerLabel;

  /// The search text. One is created and disposed by the input when null.
  final TextEditingController? searchController;

  /// Reports every edit of the search.
  final ValueChanged<String>? onSearchChanged;

  /// The search field's hint.
  final String? searchPlaceholder;

  /// The search field's accessible name.
  final String searchLabel;

  @override
  State<CloudyFilterBar> createState() => _CloudyFilterBarState();
}

/// A chip the bar shows: live, or closing on its way out.
class _Shown {
  /// Constructs a live chip entry.
  // ignore: unnecessary_type_name_in_constructor
  _Shown(this.filter);

  CloudyFilter filter;
  bool closing = false;
}

class _CloudyFilterBarState extends State<CloudyFilterBar> {
  late List<_Shown> _shown = [for (final f in widget.filters) _Shown(f)];
  bool _picking = false;

  @override
  void didUpdateWidget(covariant CloudyFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _shown = _merge(_shown, widget.filters);
    // A picker that goes away takes its open state with it.
    if (widget.options == null) _picking = false;
  }

  /// The live filters in their order, each closing chip kept where it stood
  /// (after the live chip it followed) until its exit ends.
  List<_Shown> _merge(List<_Shown> was, List<CloudyFilter> live) {
    final byId = {for (final s in was) s.filter.id: s};
    final liveIds = {for (final f in live) f.id};
    final next = <_Shown>[
      for (final f in live)
        (byId[f.id] ?? _Shown(f))
          ..filter = f
          ..closing = false,
    ];
    for (var i = 0; i < was.length; i++) {
      final s = was[i];
      if (liveIds.contains(s.filter.id)) continue;
      s.closing = true;
      final before = i == 0 ? null : was[i - 1].filter.id;
      final at = before == null
          ? 0
          : next.indexWhere((n) => n.filter.id == before) + 1;
      next.insert(at, s);
    }
    return next;
  }

  void _gone(Object id) {
    if (!mounted) return;
    setState(() => _shown.removeWhere((s) => s.closing && s.filter.id == id));
  }

  void _pick(bool open) => setState(() => _picking = open);

  // A row is ticked while its option's id is among the filters; an untick
  // reports the chip's own filter.
  Widget _picker(List<CloudyFilter> options) {
    final ticked = {for (final f in widget.filters) f.id: f};
    final onAdd = widget.onAdd;
    return CloudyMenu(
      open: _picking,
      onOpenChanged: _pick,
      semanticLabel: widget.pickerLabel,
      anchor: CloudyButton(
        label: widget.pickerLabel,
        icon: CloudyIcons.filter,
        variant: CloudyButtonVariant.secondary,
        size: CloudyButtonSize.sm,
        onPressed: () => _pick(!_picking),
      ),
      items: [
        for (final option in options)
          if (ticked[option.id] case final filter?)
            CloudyMenuItem(
              label: option.label,
              checked: true,
              onToggled: (_) => widget.onRemove(filter),
            )
          else
            CloudyMenuItem(
              label: option.label,
              checked: false,
              onToggled: onAdd == null ? null : (_) => onAdd(option),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return CloudyReadingOrder(
      child: _FilterRow(
        children: [
          KeyedSubtree(
            key: const ValueKey('cloudyFilterSearch'),
            child: CloudyInput(
              controller: widget.searchController,
              onChanged: widget.onSearchChanged,
              placeholder: widget.searchPlaceholder,
              semanticLabel: widget.searchLabel,
              leading: const CloudyIcon(CloudyIcons.search),
            ),
          ),
          if (widget.options case final options?) _picker(options),
          for (final s in _shown)
            _AnimatedChip(
              key: ValueKey(('cloudyFilterChip', s.filter.id)),
              closing: s.closing,
              onGone: () => _gone(s.filter.id),
              child: CloudyTag(
                s.filter.label,
                variant: CloudyTagVariant.info,
                dot: true,
                onRemove: () => widget.onRemove(s.filter),
                removeLabel: 'Remove ${s.filter.label} filter',
              ),
            ),
        ],
      ),
    );
  }
}

/// `chip-in` on arrival (opacity 0 -> 1, scale 0.85 -> 1 over --dur-near,
/// ease-out; on Android the scale on the fast spring); `chip-out` while
/// [closing] (back to 0 / 0.85 over --dur-out-near, the standard ease), then
/// [onGone]. Reduced motion keeps both fades and drops the scale. A closing
/// chip takes no press.
class _AnimatedChip extends StatefulWidget {
  /// Constructs the animated chip.
  // ignore: unnecessary_type_name_in_constructor
  const _AnimatedChip({
    required this.closing,
    required this.onGone,
    required this.child,
    super.key,
  });

  final bool closing;
  final VoidCallback onGone;
  final Widget child;

  @override
  State<_AnimatedChip> createState() => _AnimatedChipState();
}

class _AnimatedChipState extends State<_AnimatedChip>
    with TickerProviderStateMixin {
  // The fade and the scale run apart: on Android the scale springs, past 1
  // and back, while the fade keeps the web's curve and clock. The web keeps
  // `.filter-chip`'s fades under reduced motion, so the OS disable-animations
  // flag must not cut the fade to the 5% a normal controller runs under it.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The first phase reads the platform, which initState cannot.
    if (_started) return;
    _started = true;
    widget.closing ? _leave() : _enter();
  }

  @override
  void didUpdateWidget(covariant _AnimatedChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.closing == oldWidget.closing) return;
    widget.closing ? _leave() : _enter();
  }

  void _enter() {
    final pop = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
    );
    _fade.animateTo(
      1,
      duration: CloudyMotion.near,
      curve: CloudyMotion.easeOut,
    );
    _scale.animateTo(1, duration: pop.duration, curve: pop.move);
  }

  void _leave() {
    _scale.animateBack(
      0,
      duration: CloudyMotion.outNear,
      curve: CloudyMotion.standard,
    );
    unawaited(
      _fade
          .animateBack(
            0,
            duration: CloudyMotion.outNear,
            curve: CloudyMotion.standard,
          )
          .then((_) {
            if (widget.closing) widget.onGone();
          }),
    );
  }

  @override
  void dispose() {
    _fade.dispose();
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = cloudyReduceMotion(context);
    return AnimatedBuilder(
      animation: Listenable.merge([_fade, _scale]),
      builder: (context, child) {
        final scale = reduce ? 1.0 : 0.85 + 0.15 * _scale.value;
        return Opacity(
          opacity: _fade.value,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(scale, scale, 1),
            child: child,
          ),
        );
      },
      child: IgnorePointer(ignoring: widget.closing, child: widget.child),
    );
  }
}

/// `.filter-bar`: a wrapping row with an 8px gap both ways, items centred
/// on their line. The first child is the search, `flex: 1 1 220px` with
/// `max-width: 320px`: it opens the first line at its 220 basis (or the row,
/// when narrower), the chips fill that line and wrap, and then the search
/// grows into whatever its line has left, up to 320.
class _FilterRow extends MultiChildRenderObjectWidget {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  const _FilterRow({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFilterRow(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderFilterRow renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _FilterRowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderFilterRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FilterRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FilterRowParentData> {
  /// Constructs the render row.
  // ignore: unnecessary_type_name_in_constructor
  _RenderFilterRow(this._textDirection);

  static const double _gap = CloudySpace.s2;
  static const double _basis = 220;
  static const double _cap = 320;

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
    if (child.parentData is! _FilterRowParentData) {
      child.parentData = _FilterRowParentData();
    }
  }

  List<RenderBox> get _chips {
    final out = <RenderBox>[];
    var child = childAfter(firstChild!);
    while (child != null) {
      out.add(child);
      child = childAfter(child);
    }
    return out;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _chips.fold(
    math.min(_basis, firstChild!.getMinIntrinsicWidth(height)),
    (w, c) => math.max(w, c.getMaxIntrinsicWidth(height)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _chips.fold(_cap, (w, c) => w + _gap + c.getMaxIntrinsicWidth(height));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _layout(BoxConstraints(maxWidth: width), dry: true).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false);
  }

  /// Lays the row out (or, [dry], only sizes it): lines by the search's
  /// basis, then the search's grown width on the first line.
  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final loose = BoxConstraints(maxWidth: width);
    final chips = _chips;
    final chipSizes = [
      for (final c in chips)
        if (dry)
          c.getDryLayout(loose)
        else
          (c..layout(loose, parentUsesSize: true)).size,
    ];
    final basis = math.min(_basis, width);
    // lines[i] holds indices into chips; line 0 opens with the search.
    final lines = <List<int>>[[]];
    var x = basis;
    for (var i = 0; i < chips.length; i++) {
      final w = chipSizes[i].width;
      final fits = x + _gap + w <= width + precisionErrorTolerance;
      if (fits) {
        lines.last.add(i);
        x += _gap + w;
      } else {
        lines.add([i]);
        x = w;
      }
    }
    final firstLineChips = lines.first.fold<double>(
      0,
      (sum, i) => sum + _gap + chipSizes[i].width,
    );
    final searchWidth = math.min(_cap, math.max(basis, width - firstLineChips));
    final searchConstraints = BoxConstraints.tightFor(width: searchWidth);
    final search = firstChild!;
    final searchSize = dry
        ? search.getDryLayout(searchConstraints)
        : (search..layout(searchConstraints, parentUsesSize: true)).size;

    var top = 0.0;
    for (var l = 0; l < lines.length; l++) {
      final heights = [
        if (l == 0) searchSize.height,
        for (final i in lines[l]) chipSizes[i].height,
      ];
      final line = heights.fold<double>(0, math.max);
      if (!dry) {
        var cursor = 0.0;
        void place(RenderBox box, Size boxSize) {
          final dx = _textDirection == TextDirection.rtl
              ? width - cursor - boxSize.width
              : cursor;
          (box.parentData! as _FilterRowParentData).offset = Offset(
            dx,
            top + (line - boxSize.height) / 2,
          );
          cursor += boxSize.width + _gap;
        }

        if (l == 0) place(search, searchSize);
        for (final i in lines[l]) {
          place(chips[i], chipSizes[i]);
        }
      }
      top += line + (l == lines.length - 1 ? 0 : _gap);
    }
    return constraints.constrain(Size(width, top));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
