// CloudyBanner: the banner (components.css "---- Banner ----" and the shared
// tinted-panel shell under "---- Callout / alert ----", references/status.md
// "Banner"). One per page, at the top: a condition the whole page is under.
// The callout's material (a 6 percent status tint mixed opaque into
// surface1, the lit edge, r2) on a wrapping flex row: the status glyph, the
// body on a 200px basis that grows, the actions, the dismiss. Under the width
// the row needs, the actions drop to their own row and end at its right edge.
// The bleed form spans its parent, square-cornered over a line-soft bottom
// edge, and holds its row to the page column (`.banner-inner`), the navbar's
// own construction. Dismissing plays the `.closing` exit (fade and a 4px rise
// over the exit duration; reduced motion keeps the fade) and then calls
// onDismiss, the web's "hold the costume, then remove the node".
import 'dart:math' as math;

import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The condition's level. [info] folds into the accent (the web's `--info` is
/// `var(--accent)`).
enum CloudyBannerVariant {
  /// `.banner-info`, `i-info`.
  info,

  /// `.banner-success`, `i-success`.
  success,

  /// `.banner-warning`, `i-warning`.
  warning,

  /// `.banner-danger`, `i-error`.
  danger,
}

/// The banner's status colour (the tint and the glyph) for [variant].
Color cloudyBannerStatus(CloudyPalette p, CloudyBannerVariant variant) =>
    switch (variant) {
      CloudyBannerVariant.info => p.accent,
      CloudyBannerVariant.success => p.success,
      CloudyBannerVariant.warning => p.warning,
      CloudyBannerVariant.danger => p.danger,
    };

/// The banner's ground: 6 percent of the status colour mixed into surface1.
Color cloudyBannerTint(CloudyPalette p, CloudyBannerVariant variant) =>
    Color.alphaBlend(
      cloudyBannerStatus(p, variant).withValues(alpha: 0.06),
      p.surface1,
    );

/// The dismiss control's (glyph, fill): `--text-3` bare at rest, the remove
/// hover's `--danger` on `--well` when hovered.
({Color glyph, Color fill}) cloudyBannerCloseColors(
  CloudyPalette p, {
  required bool hovered,
}) => hovered
    ? (glyph: p.danger, fill: p.well)
    : (glyph: p.text3, fill: p.well.withValues(alpha: 0));

const Map<CloudyBannerVariant, CloudyIcons> _glyphs = {
  CloudyBannerVariant.info: CloudyIcons.info,
  CloudyBannerVariant.success: CloudyIcons.success,
  CloudyBannerVariant.warning: CloudyIcons.warning,
  CloudyBannerVariant.danger: CloudyIcons.error,
};

/// One widget for the banner.
///
/// ```dart
/// CloudyBanner(
///   variant: CloudyBannerVariant.warning,
///   title: 'Your card expires in 6 days',
///   text: 'Runs keep going until 7 september, then queue.',
///   actions: [
///     CloudyButton(label: 'Update card', size: CloudyButtonSize.sm,
///         onPressed: openBilling),
///   ],
///   onDismiss: hideNotice,
///   dismissLabel: 'Dismiss the card notice',
/// )
/// ```
///
/// A banner with nothing to say does not render; disabled belongs to its
/// actions. The banner is a status (an alert when danger) over a live region,
/// so a screen reader announces a banner that arrives after load.
class CloudyBanner extends StatefulWidget {
  /// Constructs a [CloudyBanner].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBanner({
    required this.text,
    super.key,
    this.title,
    this.variant = CloudyBannerVariant.info,
    this.actions = const [],
    this.onDismiss,
    this.dismissLabel,
    this.icon,
    this.bleed = false,
  }) : assert(
         onDismiss == null || dismissLabel != null,
         'CloudyBanner: a dismissible banner names its dismiss control',
       );

  /// What the condition means and what to do; wraps anywhere.
  final String text;

  /// The condition, one line above [text].
  final String? title;

  /// The condition's level: the tint and the status glyph.
  final CloudyBannerVariant variant;

  /// The way out, laid in a wrapping row (small buttons).
  final List<Widget> actions;

  /// Called once the exit has played. Null drops the dismiss control.
  final VoidCallback? onDismiss;

  /// The dismiss control's accessible name, required with [onDismiss].
  final String? dismissLabel;

  /// Replaces the status glyph in the icon slot: a running operation puts a
  /// spinner there. Null draws the variant's sprite glyph.
  final Widget? icon;

  /// The full-bleed form (`.banner-bleed`), for a banner placed outside the
  /// page column: it spans its parent and holds its row to the column.
  final bool bleed;

  @override
  State<CloudyBanner> createState() => _CloudyBannerState();
}

class _CloudyBannerState extends State<CloudyBanner> {
  bool _closing = false;

  void _dismiss() {
    if (_closing) return;
    setState(() => _closing = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final status = cloudyBannerStatus(p, widget.variant);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final title = widget.title;
    final body = Column(
      key: const ValueKey('cloudyBannerText'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null) ...[
          Text(
            title,
            style: CloudyType.base.copyWith(
              fontWeight: CloudyType.w500,
              height: 1.35,
              color: p.text,
            ),
          ),
          const SizedBox(height: 2),
        ],
        Text(widget.text, style: CloudyType.base.copyWith(color: p.text2)),
      ],
    );
    final flow = _BannerFlow(
      roles: [
        _Role.icon,
        _Role.body,
        if (widget.actions.isNotEmpty) _Role.actions,
        if (widget.onDismiss != null) _Role.close,
      ],
      gap: CloudySpace.s3,
      children: [
        IconTheme(
          data: IconThemeData(color: status, size: 16),
          child: SizedBox.square(
            dimension: 16,
            child: widget.icon ?? CloudyIcon(_glyphs[widget.variant]!),
          ),
        ),
        body,
        if (widget.actions.isNotEmpty)
          Wrap(
            spacing: CloudySpace.s2,
            runSpacing: CloudySpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: widget.actions,
          ),
        if (widget.onDismiss != null)
          _BannerClose(label: widget.dismissLabel!, onPressed: _dismiss),
      ],
    );
    // The bleed gutter is the page's: --space-8, --space-4 at 768px and
    // under (the web's inclusive `max-width: 768px`).
    final gutter = MediaQuery.sizeOf(context).width <= 768
        ? CloudySpace.s4
        : CloudySpace.s8;
    final banner = Container(
      key: const ValueKey('cloudyBannerBody'),
      padding: EdgeInsets.symmetric(
        horizontal: widget.bleed ? gutter : CloudySpace.s4,
        vertical: CloudySpace.s3,
      ),
      decoration: BoxDecoration(
        color: cloudyBannerTint(p, widget.variant),
        borderRadius: widget.bleed ? null : CloudyRadii.allR2,
        border: widget.bleed
            ? Border(
                top: p.litEdge.top,
                bottom: BorderSide(color: p.lineSoft),
              )
            : p.litEdge,
      ),
      child: widget.bleed
          // `.banner-inner`: the page column minus the page's own gutter,
          // centred, so the row starts at the page's first word.
          ? Center(
              heightFactor: 1,
              child: ConstrainedBox(
                key: const ValueKey('cloudyBannerInner'),
                constraints: const BoxConstraints(
                  maxWidth: CloudyLayout.pageW - 2 * CloudySpace.s8,
                ),
                child: flow,
              ),
            )
          : flow,
    );
    // status.md: `role="status"`, `role="alert"` on danger. The framework
    // rejects a role and a live region on one node, and only the live region
    // announces on iOS and Android, so the role node wraps the live one.
    return Semantics(
      container: true,
      role: widget.variant == CloudyBannerVariant.danger
          ? SemanticsRole.alert
          : SemanticsRole.status,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: _closing ? 1 : 0),
          duration: CloudyMotion.outNear,
          curve: CloudyMotion.standard,
          onEnd: () {
            if (_closing) widget.onDismiss?.call();
          },
          builder: (context, t, child) => Opacity(
            opacity: 1 - t,
            child: Transform.translate(
              offset: Offset(0, reduce ? 0 : -4 * t),
              child: child,
            ),
          ),
          child: banner,
        ),
      ),
    );
  }
}

/// The banner's `.close`: a bare 30px square (44px on a coarse pointer), r1,
/// the `i-x` glyph at 14px in `--text-3`; hover paints the remove costume,
/// `--danger` on `--well`, over the tint duration. The web's press block does
/// not name it, so it does not squash. The focus ring paints outside the box
/// without taking layout, like the web's outline.
class _BannerClose extends StatefulWidget {
  /// Constructs the dismiss control.
  // ignore: unnecessary_type_name_in_constructor
  const _BannerClose({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_BannerClose> createState() => _BannerCloseState();
}

class _BannerCloseState extends State<_BannerClose> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final platform = Theme.of(context).platform;
    final coarse =
        platform == TargetPlatform.iOS || platform == TargetPlatform.android;
    final side = coarse ? CloudyControls.minTarget : CloudyControls.sm;
    return CloudyPress(
      onPressed: widget.onPressed,
      focusNode: _focusNode,
      semanticLabel: widget.label,
      squash: false,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final colors = cloudyBannerCloseColors(p, hovered: hovered);
            // cloudyFocusRing reserves 5px a side; the overflow box hands that
            // back so the control keeps the web's box.
            return SizedBox.square(
              dimension: side,
              child: OverflowBox(
                maxWidth: side + 10,
                maxHeight: side + 10,
                child: cloudyFocusRing(
                  focused: focused,
                  accent: p.accent,
                  radius: CloudyRadii.r1,
                  // The box is the platform's; only the colours ride the
                  // tint clock.
                  child: SizedBox.square(
                    dimension: side,
                    child: AnimatedContainer(
                      key: const ValueKey('cloudyBannerClose'),
                      duration: CloudyMotion.tint,
                      curve: CloudyMotion.standard,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.fill,
                        borderRadius: CloudyRadii.all,
                      ),
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: colors.glyph),
                        duration: CloudyMotion.tint,
                        curve: CloudyMotion.standard,
                        builder: (context, color, _) => IconTheme(
                          data: IconThemeData(color: color),
                          child: const CloudyIcon(
                            CloudyIcons.x,
                            size: CloudyIconSize.sm,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
    );
  }
}

enum _Role { icon, body, actions, close }

/// The banner's wrapping flex row, `display: flex; flex-wrap: wrap; gap`,
/// `align-items: center`: the body on `flex: 1 1 200px`, the actions and the
/// close each taking `margin-left: auto`, the close giving its own up when it
/// directly follows the actions.
class _BannerFlow extends MultiChildRenderObjectWidget {
  /// Constructs the flow.
  // ignore: unnecessary_type_name_in_constructor
  const _BannerFlow({
    required this.roles,
    required this.gap,
    required super.children,
  });

  final List<_Role> roles;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBannerFlow(roles: roles, gap: gap);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBannerFlow renderObject,
  ) {
    renderObject
      ..roles = roles
      ..gap = gap;
  }
}

class _BannerFlowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderBannerFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BannerFlowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BannerFlowParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderBannerFlow({required this._roles, required this._gap});

  /// `.banner-body { flex: 1 1 200px }`.
  static const double _bodyBasis = 200;

  List<_Role> _roles;
  double _gap;

  List<_Role> get roles => _roles;
  set roles(List<_Role> value) {
    if (listEquals(value, _roles)) return;
    _roles = value;
    markNeedsLayout();
  }

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BannerFlowParentData) {
      child.parentData = _BannerFlowParentData();
    }
  }

  List<RenderBox> get _kids => getChildrenAsList();

  double _basis(int i, RenderBox kid) => _roles[i] == _Role.body
      ? _bodyBasis
      : kid.getMaxIntrinsicWidth(double.infinity);

  double _minWidth(int i, RenderBox kid) => switch (_roles[i]) {
    // `min-width: 0` on the body; the actions keep min-content; the glyph and
    // the close do not shrink.
    _Role.body => 0,
    _Role.actions => kid.getMinIntrinsicWidth(double.infinity),
    _Role.icon || _Role.close => _basis(i, kid),
  };

  bool _autoMargin(int i) =>
      _roles[i] == _Role.actions ||
      (_roles[i] == _Role.close && (i == 0 || _roles[i - 1] != _Role.actions));

  /// Breaks the items into lines and resolves each item's width: the CSS
  /// flex-wrap line break on hypothetical main sizes, then flex-grow (the
  /// body) or flex-shrink (the body and the actions, scaled by basis) per line.
  List<List<(int, double)>> _lines(double width) {
    final kids = _kids;
    final lines = <List<int>>[];
    var used = 0.0;
    for (var i = 0; i < kids.length; i++) {
      final b = _basis(i, kids[i]);
      if (lines.isNotEmpty && used + _gap + b <= width + 1e-9) {
        lines.last.add(i);
        used += _gap + b;
      } else {
        lines.add([i]);
        used = b;
      }
    }
    return [for (final line in lines) _resolve(line, kids, width)];
  }

  List<(int, double)> _resolve(List<int> line, List<RenderBox> kids, double w) {
    final widths = {for (final i in line) i: _basis(i, kids[i])};
    double free() =>
        w - widths.values.fold(0.0, (a, b) => a + b) - _gap * (line.length - 1);
    final body = line.where((i) => _roles[i] == _Role.body);
    if (free() > 0 && body.isNotEmpty) {
      widths[body.first] = widths[body.first]! + free();
    }
    final frozen = <int>{
      for (final i in line)
        if (_roles[i] == _Role.icon || _roles[i] == _Role.close) i,
    };
    while (free() < -1e-9 && frozen.length < line.length) {
      final open = line.where((i) => !frozen.contains(i)).toList();
      final scaled = open.fold<double>(0, (a, i) => a + _basis(i, kids[i]));
      if (scaled <= 0) break;
      final deficit = -free();
      var clamped = false;
      for (final i in open) {
        final target = widths[i]! - deficit * _basis(i, kids[i]) / scaled;
        final floor = _minWidth(i, kids[i]);
        if (target <= floor) {
          widths[i] = floor;
          frozen.add(i);
          clamped = true;
        }
      }
      if (!clamped) {
        for (final i in open) {
          widths[i] = widths[i]! - deficit * _basis(i, kids[i]) / scaled;
        }
        break;
      }
    }
    return [for (final i in line) (i, widths[i]!)];
  }

  BoxConstraints _childConstraints(int i, double width) =>
      _roles[i] == _Role.body || _roles[i] == _Role.actions
      ? BoxConstraints.tightFor(width: width)
      : BoxConstraints(maxWidth: width);

  double _width(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : _kids.indexed.fold(
          _gap * math.max(0, childCount - 1),
          (a, e) => a + _basis(e.$1, e.$2),
        );

  Size _run(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints c) layoutChild, {
    bool position = false,
  }) {
    final kids = _kids;
    final width = _width(constraints);
    var y = 0.0;
    final lines = _lines(width);
    for (var l = 0; l < lines.length; l++) {
      final line = lines[l];
      final sizes = [
        for (final (i, w) in line)
          layoutChild(kids[i], _childConstraints(i, w)),
      ];
      final lineHeight = sizes.fold<double>(0, (a, s) => math.max(a, s.height));
      if (position) {
        final used =
            sizes.fold<double>(0, (a, s) => a + s.width) +
            _gap * (line.length - 1);
        final autos = line.where((e) => _autoMargin(e.$1)).length;
        final margin = autos == 0
            ? 0.0
            : math.max<double>(0, width - used) / autos;
        var x = 0.0;
        for (var k = 0; k < line.length; k++) {
          final i = line[k].$1;
          if (_autoMargin(i)) x += margin;
          (kids[i].parentData! as _BannerFlowParentData).offset = Offset(
            x,
            y + (lineHeight - sizes[k].height) / 2,
          );
          x += sizes[k].width + _gap;
        }
      }
      y += lineHeight + (l == lines.length - 1 ? 0 : _gap);
    }
    return constraints.constrain(Size(width, y));
  }

  @override
  void performLayout() {
    size = _run(constraints, ChildLayoutHelper.layoutChild, position: true);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _run(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _kids.indexed.fold(0, (a, e) => math.max(a, _minWidth(e.$1, e.$2)));

  @override
  double computeMaxIntrinsicWidth(double height) => _kids.indexed.fold(
    _gap * math.max(0, childCount - 1),
    (a, e) =>
        a + math.max(_basis(e.$1, e.$2), e.$2.getMaxIntrinsicWidth(height)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _run(
    BoxConstraints(maxWidth: width),
    (child, c) => Size(c.maxWidth, child.getMinIntrinsicHeight(c.maxWidth)),
  ).height;

  @override
  double computeMaxIntrinsicHeight(double width) => _run(
    BoxConstraints(maxWidth: width),
    (child, c) => Size(c.maxWidth, child.getMaxIntrinsicHeight(c.maxWidth)),
  ).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
