// CloudyModal: the centred dialog (components.css "---- Modal ----"), opened
// as a route by showCloudyModal, which resolves to the value passed to
// Navigator.pop. The panel sits centred in the `.modal-backdrop`'s 16px
// gutter at every width, inside the safe area (the phone's viewport),
// min(560, safe width - 32) wide and at most 92% of the safe height: a head
// under a --line-soft hairline, a scrolling body under the scroll-edge fade,
// the actions end-aligned over a --line-soft hairline. On iOS 26+ it is one
// static glass pane in Apple's alert corner; everywhere else, and under
// Reduce Transparency, the opaque surface-1 on --r-2 with --elev-float. The
// flat --backdrop scrim fades on its colour.
// The entrance is `popover-in` over --dur-near, the exit `popover-out` at 0.6x;
// reduced motion keeps the fades and drops the moves. The route owns back,
// Escape, the scrim tap, the focus trap and the focus return.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/popover.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Apple's alert corner on iOS 26+, its own setting read in-app on the iOS
/// 27 simulator: `UIAlertController`'s background view's 34pt corner radius.
const double _iosAlertRadius = 34;

/// Whether the OS is Apple's, where Material's dialogs and sheets carry no
/// route label of their own (`AlertDialog`, `ModalBottomSheetRoute`).
bool get cloudyApple =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// The web modal's width cap, `min(560px, 100%)`.
const double _maxWidth = 560;

/// The web modal's height cap, `max-height: 92dvh`.
const double _maxHeightShare = 0.92;

/// `.modal-head` and `.modal-actions`: 16 by 20.
const EdgeInsets _rowPadding = EdgeInsets.symmetric(
  vertical: CloudySpace.s4,
  horizontal: CloudySpace.s5,
);

/// The centred dialog's surface: a [head] under a hairline, a scrolling
/// [body], and [actions] end-aligned over a hairline, 8px apart.
///
/// ```dart
/// final discard = await showCloudyModal<bool>(
///   context: context,
///   builder: (context) => CloudyModal(
///     head: const Text('Discard changes?'),
///     body: const Text('Your edits will be lost.'),
///     actions: [
///       CloudyButton(
///         label: 'Cancel',
///         variant: CloudyButtonVariant.secondary,
///         onPressed: () => Navigator.pop(context, false),
///       ),
///       CloudyButton(
///         label: 'Discard',
///         variant: CloudyButtonVariant.danger,
///         onPressed: () => Navigator.pop(context, true),
///       ),
///     ],
///   ),
/// );
/// ```
class CloudyModal extends StatelessWidget {
  /// Constructs a [CloudyModal].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyModal({
    required this.body,
    super.key,
    this.head,
    this.actions = const [],
  }) : _alert = false,
       _bodyless = false,
       _cancelLeads = false;

  @internal
  /// The alert's form (`showCloudyAlert`): with no [body] the head's hairline
  /// is the one between the title and the actions; three or more actions,
  /// or two that do not fit one row, stack, each at the full width; with
  /// `cancelLeads` the first
  /// action is the cancel one, leftmost in a row and last in a stack.
  /// Internal.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyModal.alert({
    required Widget this.head,
    required this.actions,
    required this._cancelLeads,
    Widget? body,
    super.key,
  }) : body = body ?? const SizedBox.shrink(),
       _alert = true,
       _bodyless = body == null;

  final bool _alert;
  final bool _bodyless;
  final bool _cancelLeads;

  /// The head row, set in `.modal-title` (600, 16px, line height 1.3, the
  /// text tier), announced as a header; on iOS and macOS it names the
  /// dialog.
  final Widget? head;

  /// The body, scrolling inside the height cap.
  final Widget body;

  /// The actions, end-aligned 8px apart; they stack when they do not fit.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final rule = BorderSide(color: p.lineSoft);
    final title = CloudyType.scaled(
      CloudyType.md,
      MediaQuery.textScalerOf(context),
    ).copyWith(fontWeight: CloudyType.w600, height: 1.3, color: p.text);
    final head = this.head;
    final headRow = head == null
        ? null
        // The hairline takes layout below the padding, as the web's border
        // does.
        : Container(
            key: const ValueKey('cloudyModalHead'),
            decoration: BoxDecoration(border: Border(bottom: rule)),
            padding: _rowPadding,
            child: Semantics(
              container: true,
              header: true,
              // On Apple's platforms the head names the dialog; elsewhere
              // the panel's dialog label does.
              namesRoute: cloudyApple ? true : null,
              child: DefaultTextStyle.merge(style: title, child: head),
            ),
          );
    final actionRow = actions.isEmpty
        ? null
        : Container(
            key: const ValueKey('cloudyModalActions'),
            decoration: _bodyless && head != null
                ? null
                : BoxDecoration(border: Border(top: rule)),
            padding: _rowPadding,
            child: CloudyReadingOrder(
              child: _alert
                  ? _AlertActions(cancelLeads: _cancelLeads, children: actions)
                  : OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: CloudySpace.s2,
                      overflowSpacing: CloudySpace.s2,
                      children: actions,
                    ),
            ),
          );
    const bodyPadding = EdgeInsets.all(CloudySpace.s5);
    if (_alert) {
      // Apple's alert's two regions: the title over the message, and the
      // actions, each scrolling inside the share the height cap leaves it,
      // so focus scrolls a stacked action into view.
      return _AlertSplit(
        children: [
          SingleChildScrollView(
            key: const ValueKey('cloudyModalText'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?headRow,
                if (!_bodyless)
                  Padding(
                    key: const ValueKey('cloudyModalBody'),
                    padding: bodyPadding,
                    child: body,
                  ),
              ],
            ),
          ),
          if (actionRow != null)
            SingleChildScrollView(
              key: const ValueKey('cloudyModalActionsScroll'),
              // The text alone keeps the route's primary controller, which
              // PageDown scrolls with focus outside both regions: a second
              // position on it fails a ScrollAction invoked from outside both
              // regions.
              primary: false,
              child: actionRow,
            ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?headRow,
        Flexible(
          // `.modal-body` wears the scroll-edge fade; the head and the
          // actions stay outside the mask.
          child: CloudyScrollFade(
            axis: Axis.vertical,
            child: SingleChildScrollView(
              key: const ValueKey('cloudyModalBody'),
              padding: bodyPadding,
              child: body,
            ),
          ),
        ),
        ?actionRow,
      ],
    );
  }
}

/// The alert's two regions, the text over the actions: each at its own height
/// while both fit the height cap; past it the actions keep their height while
/// the text takes the rest and scrolls, and when the title and the actions
/// alone outgrow the cap, the actions take what the text leaves them, at
/// least half, and scroll too.
class _AlertSplit extends MultiChildRenderObjectWidget {
  /// Constructs the regions.
  // ignore: unnecessary_type_name_in_constructor
  const _AlertSplit({required super.children});

  @override
  _RenderAlertSplit createRenderObject(BuildContext context) =>
      _RenderAlertSplit();
}

class _AlertSplitParentData extends ContainerBoxParentData<RenderBox>;

class _RenderAlertSplit extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AlertSplitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AlertSplitParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AlertSplitParentData) {
      child.parentData = _AlertSplitParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList().fold(
    0,
    (widest, c) => math.max(widest, c.getMinIntrinsicWidth(height)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList().fold(
    0,
    (widest, c) => math.max(widest, c.getMaxIntrinsicWidth(height)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => getChildrenAsList().fold(
    0,
    (sum, c) => sum + c.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => getChildrenAsList().fold(
    0,
    (sum, c) => sum + c.getMaxIntrinsicHeight(width),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, (child, c) => child.getDryLayout(c));

  @override
  void performLayout() {
    size = _layout(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure, {
    bool place = false,
  }) {
    final children = getChildrenAsList();
    if (children.isEmpty) return constraints.smallest;
    final width = constraints.maxWidth;
    final cap = constraints.maxHeight;
    final free = width.isFinite
        ? BoxConstraints.tightFor(width: width)
        : const BoxConstraints();
    final sizes = [for (final c in children) measure(c, free)];
    final natural = [for (final size in sizes) size.height];
    var heights = natural;
    final total = natural.fold<double>(0, (sum, h) => sum + h);
    if (total > cap && children.length == 2) {
      final actions = math.min(natural[1], math.max(cap - natural[0], cap / 2));
      heights = [math.min(natural[0], cap - actions), actions];
      for (final (i, child) in children.indexed) {
        measure(
          child,
          free.copyWith(minHeight: heights[i], maxHeight: heights[i]),
        );
      }
    } else if (total > cap) {
      heights = [cap];
      measure(children.first, free.copyWith(minHeight: cap, maxHeight: cap));
    }
    var y = 0.0;
    for (final (i, child) in children.indexed) {
      if (place) {
        (child.parentData! as _AlertSplitParentData).offset = Offset(0, y);
      }
      y += heights[i];
    }
    final widest = sizes.fold<double>(0, (w, size) => math.max(w, size.width));
    return constraints.constrain(Size(width.isFinite ? width : widest, y));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The alert's actions: one or two in an end-aligned row, 8px apart, when they
/// fit; else, and always from three, a stack, 8px apart, each at the full
/// width, as Apple's alert. With
/// [cancelLeads] the first child is the cancel action: it leads the row and
/// ends the stack.
class _AlertActions extends MultiChildRenderObjectWidget {
  /// Constructs the actions.
  // ignore: unnecessary_type_name_in_constructor
  const _AlertActions({required this.cancelLeads, required super.children});

  final bool cancelLeads;

  @override
  _RenderAlertActions createRenderObject(BuildContext context) =>
      _RenderAlertActions(
        cancelLeads: cancelLeads,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAlertActions renderObject,
  ) {
    renderObject
      ..cancelLeads = cancelLeads
      ..textDirection = Directionality.of(context);
  }
}

class _AlertActionsParentData extends ContainerBoxParentData<RenderBox>;

class _RenderAlertActions extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AlertActionsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AlertActionsParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderAlertActions({
    required this._cancelLeads,
    required this._textDirection,
  });

  static const double _gap = CloudySpace.s2;

  bool _cancelLeads;
  bool get cancelLeads => _cancelLeads;
  set cancelLeads(bool value) {
    if (value == _cancelLeads) return;
    _cancelLeads = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AlertActionsParentData) {
      child.parentData = _AlertActionsParentData();
    }
  }

  List<RenderBox> get _children => getChildrenAsList();

  /// The children top to bottom when stacked: the cancel one last.
  List<RenderBox> get _stacked {
    final children = _children;
    return _cancelLeads && children.length > 1
        ? [...children.skip(1), children.first]
        : children;
  }

  /// The row's width: every child at its widest, the gaps between.
  double get _rowWidth =>
      _children.fold<double>(
        0,
        (sum, c) => sum + c.getMaxIntrinsicWidth(double.infinity),
      ) +
      _gap * (childCount - 1);

  /// Whether the children sit in one row at [width]: from three they stack.
  bool _inRow(double width) => childCount < 3 && _rowWidth <= width;

  @override
  double computeMinIntrinsicWidth(double height) => _children.fold(
    0,
    (widest, c) => math.max(widest, c.getMinIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => childCount < 3
      ? (childCount == 0 ? 0 : _rowWidth)
      : _children.fold(
          0,
          (widest, c) =>
              math.max(widest, c.getMaxIntrinsicWidth(double.infinity)),
        );

  double _height(double width, double Function(RenderBox) of) {
    if (childCount == 0) return 0;
    final heights = _children.map(of);
    return _inRow(width)
        ? heights.reduce(math.max)
        : heights.reduce((a, b) => a + b) + _gap * (childCount - 1);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (c) => c.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (c) => c.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, (child, c) => child.getDryLayout(c));

  @override
  void performLayout() {
    size = _layout(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure, {
    bool place = false,
  }) {
    if (childCount == 0) return constraints.smallest;
    final width = constraints.maxWidth;
    if (_inRow(width)) {
      final loose = BoxConstraints(maxWidth: width);
      final sizes = [for (final c in _children) measure(c, loose)];
      final height = sizes.map((s) => s.height).reduce(math.max);
      final row =
          sizes.fold<double>(0, (sum, s) => sum + s.width) +
          _gap * (childCount - 1);
      if (place) {
        final rtl = _textDirection == TextDirection.rtl;
        final end = width.isFinite ? width : row;
        var x = rtl ? row : end - row;
        for (final (i, child) in _children.indexed) {
          if (rtl) x -= sizes[i].width;
          _parentData(child).offset = Offset(x, (height - sizes[i].height) / 2);
          x += rtl ? -_gap : sizes[i].width + _gap;
        }
      }
      // An unbounded width (intrinsic sizing) takes the row's own.
      return constraints.constrain(Size(width.isFinite ? width : row, height));
    }
    final full = BoxConstraints.tightFor(width: width);
    var y = 0.0;
    for (final child in _stacked) {
      final size = measure(child, full);
      if (place) _parentData(child).offset = Offset(0, y);
      y += size.height + _gap;
    }
    return constraints.constrain(Size(width, y - _gap));
  }

  static _AlertActionsParentData _parentData(RenderBox child) =>
      child.parentData! as _AlertActionsParentData;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// Shows the dialog [builder] returns (a [CloudyModal], as a rule) centred
/// over the page on the --backdrop scrim. A tap on the scrim, Escape and
/// back close it when [barrierDismissible]. Resolves to the value passed to
/// [Navigator.pop], or null.
Future<T?> showCloudyModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    CloudyModalRoute<T>(
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      settings: routeSettings,
    ),
  );
}

/// The modal's route: the --backdrop scrim as its barrier, the panel centred
/// in the window's 16px gutter. Internal; [showCloudyModal] pushes it.
class CloudyModalRoute<T> extends PopupRoute<T>
    with CloudyOverlayRouteMixin<T> {
  /// Constructs the route.
  // ignore: unnecessary_type_name_in_constructor
  CloudyModalRoute({
    required this.builder,
    required this.barrierDismissible,
    required this.barrierLabel,
    required this.themes,
    super.settings,
  });

  /// The panel's content.
  final WidgetBuilder builder;

  /// The opener's inherited themes, carried over the navigator's.
  final CapturedThemes themes;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  // The scrim is the barrier's own child, faded on its colour.
  @override
  Color? get barrierColor => null;

  // Keeps the clock's State when a pushed route's delegated transition
  // re-parents buildTransitions over a popping modal (an unkeyed clock would
  // remount mid-exit).
  final GlobalKey _clockKey = GlobalKey();

  /// The entrance, read once off the navigator the route is pushed on.
  late final CloudyMove _entrance = cloudyRouteEntrance(
    navigator!,
    token: CloudyMotion.near,
  );

  @override
  Duration get transitionDuration => _entrance.duration;

  @override
  Duration get reverseTransitionDuration => CloudyMotion.outNear;

  @override
  Widget buildModalBarrier() => cloudyRouteBarrier(this);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => cloudyRoutePage(
    this,
    themes.wrap(_CloudyModalFrame(child: Builder(builder: builder))),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = cloudyReduceMotion(context);
    // Reduced motion swaps `popover-in` for `fade-in` over --dur-near, which a
    // push on Android's spring outlasts.
    return CloudyRouteClock(
      key: _clockKey,
      animation: animation,
      span: reduce ? cloudyNearShare(transitionDuration) : 1,
      builder: (context, clock, {required closing, required entered}) =>
          cloudyPanelMotion(
            clock: clock,
            closing: closing,
            reduce: reduce,
            entrance: _entrance,
            enter: CloudyPanelMove.popover,
            exit: CloudyPanelMove.popover,
            origin: Alignment.center,
            child: child,
          ),
    );
  }
}

/// The panel centred in the safe area's 16px gutter, above the keyboard:
/// min(560, safe width - 32) wide, at most 92% of the safe height.
class _CloudyModalFrame extends StatelessWidget {
  /// Constructs the frame.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudyModalFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    // The safe area is the phone's viewport, what the web's `92dvh` and
    // centring measure: no status bar, notch or home indicator in it.
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding:
          safe +
          const EdgeInsets.all(CloudySpace.s4) +
          EdgeInsets.only(bottom: keyboard),
      child: Center(
        child: SizedBox(
          width: math.min(
            _maxWidth,
            window.width - safe.horizontal - 2 * CloudySpace.s4,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (window.height - safe.vertical) * _maxHeightShare,
            ),
            child: CloudyModalPanel(child: child),
          ),
        ),
      ),
    );
  }
}

/// The modal's panel surface: Apple's alert corner on iOS glass, --r-2 off
/// glass, never interactive, announced as a dialog. Off
/// Apple's platforms it names its route with the SDK's dialog label; on iOS
/// and macOS it leaves the name to the head, as Material's `AlertDialog`
/// does.
class CloudyModalPanel extends StatelessWidget {
  /// Constructs the panel.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyModalPanel({required this.child, super.key});

  /// The panel's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The shape is the native glass's, so it follows the OS glass runs on.
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return Semantics(
      key: const ValueKey('cloudyModalPanel'),
      role: SemanticsRole.dialog,
      scopesRoute: true,
      namesRoute: !cloudyApple ? true : null,
      label: cloudyApple ? null : MaterialLocalizations.of(context).dialogLabel,
      explicitChildNodes: true,
      child: CloudyPanelSurface(
        shape: CloudyGlassShape.radius(ios ? _iosAlertRadius : CloudyRadii.r2),
        tonalRadius: CloudyRadii.allR2,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
