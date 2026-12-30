// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a sheet pushes up as it rises: the page under it, or the lower sheet's
// card. The box that moves lies in its route for good and only paints its child
// elsewhere, so nothing is built, laid out or put under another parent when a
// sheet comes or goes. Flutter's own way (`ModalRoute.delegatedTransition`)
// wraps the page as the sheet opens and unwraps it as it closes, which builds
// the page twice, and leaves out a page whose result has another type
// (measured 2026-12-28, Flutter 3.47). Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Something that pushes the route under it up.
abstract interface class CloudyPusher {
  /// How far it pushes now, in px; 0 once it is off the screen.
  double get pushes;
}

/// What pushes one route.
class CloudyPush extends ChangeNotifier {
  CloudyPush._();

  /// What pushes [route].
  factory CloudyPush.on(Route<Object?> route) => _on[route] ??= CloudyPush._();

  static final Expando<CloudyPush> _on = Expando();

  // More than one while a sheet leaves and the next one comes.
  final Set<CloudyPusher> _pushers = {};

  /// How far up the route stands now. Asked while painting.
  double get far => _pushers.fold(0, (far, pusher) => far + pusher.pushes);

  /// [pusher] lies over the route from here on.
  void add(CloudyPusher pusher) {
    _pushers.add(pusher);
    moved();
  }

  /// [pusher] no longer does.
  void remove(CloudyPusher pusher) {
    _pushers.remove(pusher);
    moved();
  }

  static final ChangeNotifier _moves = ChangeNotifier();

  /// Notified whenever what pushes a route moves: what hangs on a part of it
  /// goes along ([CloudyHung]).
  static Listenable get moves => _moves;

  /// One of them pushes another way than before.
  void moved() {
    notifyListeners();
    _moves.notifyListeners();
  }
}

/// The box of something that hangs on a part: a panel, a dialog.
abstract interface class CloudyHangs implements RenderObject {
  /// The part's place in this box; null for none.
  CloudyHung? get hung;

  /// How much lower it will stand in this box once nothing pushes the part.
  double get lower;
}

/// What pushes a box, and how much lower that stands without.
typedef _Over = ({Set<CloudyPush> pushes, double lower});

/// Where a part stood when something was hung on it. From then on the place
/// goes along with what pushes the part, and with nothing else: the part may
/// scroll off or be gone by then. Internal.
class CloudyHung {
  /// [part] stands [at] a place in the box of [space]; a place that is no
  /// part's stays where it is there.
  CloudyHung(Rect at, RenderObject? part, RenderObject space)
    : this._(at, _over(part ?? space), _over(space));

  /// The [card] of [hanging] as a place on the screen, for what comes out of
  /// it.
  factory CloudyHung.card(Rect card, CloudyHangs hanging) {
    final own = _over(hanging);
    return CloudyHung._(
      MatrixUtils.transformRect(hanging.getTransformTo(null), card),
      (
        pushes: hanging.hung?._pushes ?? own.pushes,
        lower: hanging.lower + own.lower,
      ),
      _nothing,
    );
  }

  CloudyHung._(this._at, _Over part, _Over space)
    : _pushes = part.pushes,
      _apart = space.pushes,
      _lower = part.lower - space.lower {
    _then = _far;
  }

  final Rect _at;

  // What pushes the part, and what of that pushes the box it is read in too.
  final Set<CloudyPush> _pushes;
  final Set<CloudyPush> _apart;

  // How far it was up when it was read, and how much lower it stands once
  // nothing pushes it.
  late final double _then;
  final double _lower;

  static const _Over _nothing = (pushes: {}, lower: 0);

  static _Over _over(RenderObject box) {
    final pushes = <CloudyPush>{};
    var lower = 0.0;
    for (var up = box.parent; up != null; up = up.parent) {
      if (up is RenderCloudyPushed) {
        pushes.add(up._push);
        lower += up._push.far;
      } else if (up is CloudyHangs) {
        pushes.addAll(up.hung?._pushes ?? const {});
        lower += up.lower;
      }
    }
    return (pushes: pushes, lower: lower);
  }

  static double _sum(Set<CloudyPush> pushes) =>
      pushes.fold(0, (far, push) => far + push.far);

  double get _far => _sum(_pushes) - _sum(_apart);

  /// Where it stands now.
  Rect get now {
    final far = _far;
    return _at.translate(
      0,
      _then <= 0 || far > _then ? _then - far : _lower * (1 - far / _then),
    );
  }

  /// Where it stands once nothing pushes it.
  Rect get rest => _at.translate(0, _lower);

  /// This place on the screen, in the box of [space].
  CloudyHung within(RenderObject space) {
    final here = now;
    return CloudyHung._(
      MatrixUtils.transformRect(space.getTransformTo(null)..invert(), here),
      (pushes: _pushes, lower: rest.top - here.top),
      _over(space),
    );
  }
}

/// Paints [child], what [route] shows, as far up as it is pushed.
class CloudyPushed extends SingleChildRenderObjectWidget {
  /// Moves [child] with what pushes [route].
  const CloudyPushed({
    required this.route,
    required super.child,
    super.key,
    this.ground,
    this.paved = true,
  });

  /// The route; the same one for as long as this is there.
  final Route<Object?> route;

  /// What lies under the child where it has moved away, and what its top
  /// fades into under the status bar; null for nothing.
  final Color? ground;

  /// Whether [ground] also fills the strip the child has moved away from.
  final bool paved;

  @override
  RenderCloudyPushed createRenderObject(BuildContext context) =>
      RenderCloudyPushed(CloudyPush.on(route))
        ..ground = ground
        ..paved = paved;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyPushed renderObject,
  ) => renderObject
    ..ground = ground
    ..paved = paved;
}

/// The box of a [CloudyPushed].
class RenderCloudyPushed extends RenderProxyBox with WidgetsBindingObserver {
  /// Moves with [_push].
  RenderCloudyPushed(this._push);

  final CloudyPush _push;

  /// See [CloudyPushed.ground].
  Color? get ground => _ground;
  Color? _ground;
  set ground(Color? value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  /// See [CloudyPushed.paved].
  bool get paved => _paved;
  bool _paved = true;
  set paved(bool value) {
    if (value == _paved) return;
    _paved = value;
    markNeedsPaint();
  }

  /// The status bar's height on the screen, px.
  double get inset {
    final root = owner?.rootNode;
    if (root is! RenderView) return 0;
    final view = root.flutterView;
    return view.padding.top / view.devicePixelRatio;
  }

  /// How far off its place the child is drawn.
  Offset get off => Offset(0, -_push.far);

  /// How far above its place the child stands now, px.
  double get far => _push.far;

  /// Lays the fade of what the box pushes, [far] px up, into [ground]: solid
  /// through the status bar's [inset] px of the screen, clear another [inset]
  /// below, whole once the push passes [CloudySpace.section] px. [shape] is
  /// what stands there, in [canvas]'s coordinates, where [at] is the screen's
  /// top. Internal.
  void fade(Canvas canvas, Rect shape, double at, Color ground) {
    if (far <= 0 || inset <= 0 || shape.top >= at + inset) return;
    final band = Rect.fromLTRB(shape.left, at, shape.right, at + 2 * inset);
    final share = (far / CloudySpace.section).clamp(0.0, 1.0);
    final tone = ground.withValues(alpha: ground.a * share);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0, 0.5, 1],
        colors: [tone, tone, ground.withValues(alpha: 0)],
      ).createShader(band);
    canvas.drawRect(shape.intersect(band), paint);
  }

  // Where the last frame drew it.
  double _drawn = 0;

  void _moved() {
    if (_push.far != _drawn) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _push.addListener(_moved);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void detach() {
    WidgetsBinding.instance.removeObserver(this);
    _push.removeListener(_moved);
    super.detach();
  }

  @override
  void didChangeMetrics() => markNeedsPaint();

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, off.dy, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: off,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    final far = _drawn = _push.far;
    if (_ground case final ground? when far > 0 && paved) {
      // A px under the child's own edge: that one falls between two pixels.
      final bare = Rect.fromLTRB(
        0,
        size.height - far - 1,
        size.width,
        size.height,
      );
      context.canvas.drawRect(bare.shift(offset), Paint()..color = ground);
    }
    void moved(PaintingContext context, Offset offset) {
      super.paint(context, offset.translate(0, -far));
      if (_ground case final ground? when far > 0 && inset > 0) {
        final at = globalToLocal(Offset.zero).dy + offset.dy;
        fade(context.canvas, (Offset.zero & size).shift(offset), at, ground);
      }
    }

    // Over the page may stand what an app has round its navigator, which cuts
    // off nothing by itself.
    if (far <= 0 || localToGlobal(Offset.zero).dy <= 0) {
      _clip.layer = null;
      return moved(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      moved,
      oldLayer: _clip.layer,
    );
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// What of [box] its ancestors leave in sight in [space], the clips a pushed
/// page moved included; null when [box] is not painted. Internal.
Rect? cloudyShownIn(RenderObject box, RenderObject? space) {
  var shown = Rect.largest;
  var pushed = Offset.zero;
  var child = box;
  for (var up = child.parent; up != null; child = up, up = up.parent) {
    if (!up.paintsChild(child)) return null;
    if (up is RenderCloudyPushed) pushed += up.off;
    final clip = up.describeApproximatePaintClip(child);
    if (clip == null) continue;
    shown = shown.intersect(
      MatrixUtils.transformRect(up.getTransformTo(space), clip.shift(pushed)),
    );
  }
  return shown;
}

/// [moves], the way a platform's pages come and go, for a page a sheet can
/// push.
class CloudyPushedPages extends PageTransitionsBuilder {
  /// Lets a sheet push the pages of [moves].
  const CloudyPushedPages(this.moves, {this.pictured = false});

  /// How the pages come and go.
  final PageTransitionsBuilder moves;

  /// Whether a page comes and goes as one picture taken as it sets out. A sheet
  /// that opens meanwhile moves that picture, or the page would stand still
  /// until it has arrived and then leap.
  final bool pictured;

  @override
  Duration get transitionDuration => moves.transitionDuration;

  @override
  Duration get reverseTransitionDuration => moves.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      moves.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    Widget pushed(Widget child, {bool grounded = true}) => CloudyPushed(
      route: route,
      ground: CloudyTokens.of(context).palette.bg,
      paved: grounded,
      child: child,
    );
    final page = moves.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      pictured ? child : pushed(child),
    );
    if (!pictured) return page;
    // On its way the page below shows round the picture, never a ground. The
    // picture is drawn at the corner of its layer, wherever its box stands.
    return pushed(
      RepaintBoundary(child: page),
      grounded: animation.isCompleted,
    );
  }
}
