// CloudyModal: the centred dialog (components.css "---- Modal ----"), opened
// as a route by showCloudyModal, which resolves to the value passed to
// Navigator.pop. The panel sits centred in the `.modal-backdrop`'s 16px
// gutter at every width, inside the safe area (the phone's viewport),
// min(560, safe width - 32) wide and at most 92% of the safe height: a head
// under a --line-soft hairline, a scrolling body, the
// actions end-aligned over a --line-soft hairline. On iOS 26+ it is one
// static glass pane in Apple's alert corner; everywhere else, and under
// Reduce Transparency, the opaque surface-1 on --r-3 with --elev-float. The
// flat --backdrop scrim fades on its colour.
// The entrance is `modal-in` over --dur-far, the exit `modal-out` at 0.6x;
// reduced motion keeps the fades and drops the moves. The route owns back,
// Escape, the scrim tap, the focus trap and the focus return.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/popover.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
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
  });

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (head != null)
          // The hairline takes layout below the padding, as the web's
          // border does.
          Container(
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
          ),
        Flexible(
          child: SingleChildScrollView(
            key: const ValueKey('cloudyModalBody'),
            padding: const EdgeInsets.all(CloudySpace.s5),
            child: body,
          ),
        ),
        if (actions.isNotEmpty)
          Container(
            key: const ValueKey('cloudyModalActions'),
            decoration: BoxDecoration(border: Border(top: rule)),
            padding: _rowPadding,
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: CloudySpace.s2,
              overflowSpacing: CloudySpace.s2,
              children: actions,
            ),
          ),
      ],
    );
  }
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
  late final CloudyMove _entrance = cloudyRouteEntrance(navigator!);

  @override
  Duration get transitionDuration => _entrance.duration;

  @override
  Duration get reverseTransitionDuration => CloudyMotion.outFar;

  @override
  Widget buildModalBarrier() => cloudyRouteBarrier(this);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(_CloudyModalFrame(child: Builder(builder: builder)));

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    // Reduced motion swaps `modal-in` for `fade-in` over --dur-near.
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
            enter: CloudyPanelMove.modalIn,
            exit: CloudyPanelMove.modalOut,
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

/// The modal's panel surface: Apple's alert corner on iOS glass, --r-3 off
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
        shape: CloudyGlassShape.radius(ios ? _iosAlertRadius : CloudyRadii.r3),
        tonalRadius: CloudyRadii.allR3,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
