// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopover: the floating panel an app places itself. It has no position
// and no open state, and it owns its motion: it comes out of the edge of its
// trigger on every mount (grown.dart), and goes back there when the
// CloudyPopoverController that shows it hides it. The consumer places it, in an
// OverlayPortal as every floating panel mounts. On iOS 26+ it is one static
// glass pane on its own glass host; everywhere else, and under Reduce
// Transparency, an opaque tone over that of the page's blocks, cut free of
// whatever lies under it, with a tight corner at its trigger. The content clips
// to the corners: the native pane rounds its own material but never the Flutter
// content above it.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The floating-panel surface: a detail panel, anything an app hangs
/// off a trigger. A menu that comes out of its button is a `CloudyMenu`, and a
/// small panel that does is a `CloudyPanelRoute`.
///
/// It grows out of its trigger whenever it mounts, and glides to its new size
/// when its content changes. Its trigger is the one package control in the
/// [OverlayPortal.child] it is hung on; where that holds none or several, it
/// grows out of its [origin]. It goes back only when its [OverlayPortal] runs
/// on a [CloudyPopoverController]: that controller's
/// [CloudyPopoverController.hide] plays the exit and hides the portal at its
/// end; shown again on the way, it turns round where it stands. A plain
/// [OverlayPortalController.hide] unmounts the popover in the frame it hides,
/// so nothing plays an exit; in debug that reports a [FlutterError] naming the
/// fix.
///
/// On Android an open animated popover claims back like the drawn panels do
/// (the menu, the select's panel): a system back, a committed predictive back
/// or an Escape's maybePop closes it with its exit and keeps the page, and the
/// next back pops the page. A route pushed over the page takes the claim off
/// until the page is on top again.
///
/// ```dart
/// final popover = CloudyPopoverController();
/// final group = Object();
///
/// OverlayPortal(
///   controller: popover,
///   overlayChildBuilder: (context) => Positioned(
///     left: 16,
///     top: 64,
///     width: 240,
///     child: TapRegion(
///       groupId: group,
///       onTapOutside: (_) => popover.hide(),
///       child: CloudyPopover(child: rows),
///     ),
///   ),
///   child: TapRegion(
///     groupId: group,
///     child: CloudyButton(label: 'Build', onPressed: popover.toggle),
///   ),
/// )
/// ```
///
/// The trigger and the popover share one [TapRegion] group, so a tap on the
/// trigger is inside the popover's region and the tap toggles once instead
/// of closing and reopening.
///
/// Mount it through an [OverlayPortal]: glass never nests, so a popover
/// painted inside another glass surface reports a [FlutterError] naming
/// that fix and paints its tonal surface instead.
class CloudyPopover extends StatefulWidget {
  /// Constructs a [CloudyPopover].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPopover({
    required this.child,
    super.key,
    this.origin = AlignmentDirectional.topStart,
  });

  /// The panel's content, clipped to the panel's corners.
  final Widget child;

  /// The point it grows from and goes back to where it finds no trigger of its
  /// own, and on glass: the corner nearest what opened it. The default suits a
  /// panel hanging under its trigger's start edge; one hanging from the end
  /// edge takes [AlignmentDirectional.topEnd].
  final AlignmentGeometry origin;

  @override
  State<CloudyPopover> createState() => _CloudyPopoverState();
}

/// The [OverlayPortalController] for a portal holding a [CloudyPopover]:
/// [hide] plays the popover's exit from the pose on screen and hides the
/// portal at the exit's end, so the overlay child stays mounted until then.
/// [isShowing] reads false from [hide] on, and [show] or [toggle] during
/// the exit carries the popover back in from where it stands.
///
/// A portal whose overlay child holds no [CloudyPopover] hides at once, as
/// a plain controller does.
class CloudyPopoverController extends OverlayPortalController {
  /// Constructs a [CloudyPopoverController].
  // ignore: unnecessary_type_name_in_constructor
  CloudyPopoverController({super.debugLabel});

  _CloudyPopoverState? _popover;
  bool _leaving = false;

  @override
  bool get isShowing => super.isShowing && !_leaving;

  @override
  void show() {
    _leaving = false;
    super.show();
    _popover?._reopen();
  }

  @override
  void hide() {
    final popover = _popover;
    if (popover == null || !super.isShowing) {
      _leaving = false;
      super.hide();
      return;
    }
    if (_leaving) return;
    _leaving = true;
    popover._leave();
  }

  // The exit ended, or its popover left mid-exit: the hide the app asked for
  // lands, on a portal still mounted.
  void _left() {
    _leaving = false;
    if (super.isShowing) super.hide();
  }
}

class _CloudyPopoverState extends State<CloudyPopover>
    with TickerProviderStateMixin {
  bool _reported = false;

  // How far it is there.
  CloudyGlide? _share;
  bool _closing = false;

  // The controller of the portal the popover floats in, read at every build:
  // a CloudyPopoverController plays the exit through it. The cut report
  // reads the portal's current controller instead (`_reportCut`).
  OverlayPortalController? _portal;

  // The portal's element, cached by the same build walk and read once, at
  // the popover's removal: the portal's widget names the controller the app
  // has then.
  Element? _portalElement;

  // The claim an open animated popover holds on Android back, whose close is
  // the one the app gave the portal.
  late final CloudyPanelBack _back = CloudyPanelBack(_closeFromBack);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // An open animated popover claims back like the drawn panels: hold on
    // mount, and again whenever the route's top state shows, so a route
    // pushed over the page takes the claim off and the page back on top
    // re-holds it.
    if (!_closing) _back.hold(context);
    // The entrance reads reduced motion, which initState cannot.
    if (_share != null) return;
    _share = CloudyGlide(vsync: this)
      ..addListener(_onShare)
      ..go(context, 1, moves: false);
  }

  @override
  void activate() {
    super.activate();
    if (_share != null) _attach();
  }

  @override
  void deactivate() {
    _reportCut();
    _detach();
    super.deactivate();
  }

  @override
  void dispose() {
    _back.release();
    _share?.dispose();
    super.dispose();
  }

  // The close Android back runs: the controller the portal runs on, whose
  // CloudyPopoverController.hide() plays the exit; a plain one cuts and
  // reports in debug.
  void _closeFromBack() {
    final portal = _portal;
    if (portal == null) return;
    portal.hide();
  }

  // The one press in what the portal is hung on, as it stands now: what a
  // person touched to have the popover.
  CloudyOpener? _trigger;

  Rect? _triggerNow() {
    final trigger = _trigger;
    if (trigger == null || !trigger.mounted) {
      _trigger = _findTrigger();
    }
    final box = _trigger?.box;
    if (box == null || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(box.getTransformTo(null), _trigger!.look);
  }

  CloudyOpener? _findTrigger() {
    final portal = _portalElement;
    if (portal == null || !portal.mounted) return null;
    final found = <CloudyOpener>[];
    // The popover's own presses lie under the portal too.
    void look(Element element) {
      if (identical(element, context)) return;
      if (element case StatefulElement(:final CloudyOpener state)) {
        found.add(state);
      } else {
        element.visitChildren(look);
      }
    }

    portal.visitChildren(look);
    return found.length == 1 ? found.single : null;
  }

  void _leave() {
    _closing = true;
    _back.release();
    _share!.go(context, 0, moves: false);
    // Shown and hidden before a frame.
    if (!_share!.moving) _onShare();
  }

  // A show mid-exit, or after the exit ended and before the portal's rebuild
  // drops the popover.
  void _reopen() {
    if (!_closing) return;
    _closing = false;
    _back.hold(context);
    _share!.go(context, 1, moves: false);
  }

  void _onShare() {
    final portal = _portal;
    if (_closing &&
        !_share!.moving &&
        portal is CloudyPopoverController &&
        identical(portal._popover, this)) {
      portal._left();
    }
  }

  void _attach() {
    Element? element;
    context.visitAncestorElements((candidate) {
      if (candidate.widget is! OverlayPortal) return true;
      element = candidate;
      return false;
    });
    _portalElement = element;
    final portal = (element?.widget as OverlayPortal?)?.controller;
    if (identical(portal, _portal)) return;
    _detach();
    _portal = portal;
    if (portal is CloudyPopoverController) portal._popover = this;
  }

  void _detach() {
    final portal = _portal;
    _portal = null;
    if (portal is! CloudyPopoverController ||
        !identical(portal._popover, this)) {
      return;
    }
    portal._popover = null;
    if (!portal._leaving) return;
    // Gone mid-exit: a reparent reattaches by the frame's end and its exit
    // runs on; otherwise the app's hide lands then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (portal._popover == null && portal._leaving) portal._left();
    });
  }

  // A route pop or a portal leaving the tree takes the popover with its
  // portal still showing; a plain controller reading hidden here hid it.
  void _reportCut() {
    final element = _portalElement;
    _portalElement = null;
    if (!kDebugMode || element == null) return;
    // The portal's current controller, not the one cached at build: a swap
    // between the build and this removal leaves the cache reading whatever
    // it was last told, while the portal's widget names the controller the
    // app has now, and isShowing reads the portal that controller is
    // attached to.
    final portal = (element.widget as OverlayPortal).controller;
    if (portal is CloudyPopoverController || portal.isShowing) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'CloudyPopover hidden in the frame its portal hid.\n'
          'OverlayPortalController.hide() unmounts the overlay child at '
          "once, so the popover's exit never plays: give its OverlayPortal "
          'a CloudyPopoverController, whose hide() plays the exit before '
          'it hides.',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while removing a CloudyPopover'),
      ),
    );
  }

  void _reportNested() {
    if (_reported) return;
    _reported = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'CloudyPopover inside another glass surface.\n'
          'A floating panel never nests in glass: mount it through an '
          'OverlayPortal, so it floats in the Overlay beside the surface '
          'that opens it. Until then it paints its tonal surface.',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while building a CloudyPopover'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nested = cloudyGlassNested(context);
    if (nested) _reportNested();
    // _attach() writes the controller binding from build() on purpose: a
    // portal rebuild is the only hook that sees a swap of the controller,
    // and the binding is what the popover's exit and the claim's close run
    // through.
    _attach();
    return _back.inside(
      _Surface(
        tonal: nested,
        share: _share!,
        origin: widget.origin,
        out: _triggerNow,
        vsync: this,
        child: widget.child,
      ),
    );
  }
}

/// The panel's ground: glass on iOS 26+, else an opaque tone.
class _Surface extends StatelessWidget {
  /// Constructs the surface.
  // ignore: unnecessary_type_name_in_constructor
  const _Surface({
    required this.tonal,
    required this.share,
    required this.origin,
    required this.out,
    required this.vsync,
    required this.child,
  });

  /// Whether it may not join the glass where it stands.
  final bool tonal;

  final ValueListenable<double> share;
  final AlignmentGeometry origin;
  final ValueGetter<Rect?> out;
  final TickerProvider vsync;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // What stands over a page that nothing dims lies a tone over its blocks, as
    // a toast does.
    final tone = p.said;
    return ListenableBuilder(
      listenable: CloudyGlassSupport.instance,
      builder: (context, child) {
        final glass = CloudyGlassSupport.instance.available && !tonal;
        // One tree either way, so a flip keeps the content's state.
        return CloudyArriving(
          key: const ValueKey('cloudyPopoverEdge'),
          share: share,
          origin: origin,
          // Glass moves as one pane: its material takes no other clip.
          unfold: glass
              ? null
              : (out: out, ground: tone, page: p.bg, vsync: vsync),
          child: CloudyPanelSurface(
            tonal: tonal,
            shape: const CloudyGlassShape.radius(CloudyRadii.menu),
            tonalRadius: CloudyRadii.allMenu,
            tone: tone,
            child: CloudyGround(
              tone: glass ? CloudyTone.plain : CloudyTone.chosen,
              nested: !glass && tone == p.surface3,
              child: child!,
            ),
          ),
        );
      },
      child: child,
    );
  }
}
