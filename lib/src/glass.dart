// Native Liquid Glass behind Flutter chrome on iOS and macOS 26+, one opaque
// tonal surface everywhere else. Internal: each chrome surface (top bar, tab
// bar, floating panels, sheets, modal) exports its own widget built on these.
//
// A [CloudyGlassHost] is one platform view: an iOS UIGlassContainerEffect or a
// macOS NSGlassEffectContainerView holding one glass child per
// [CloudyGlassPane] below it. The host measures each pane after the frame and
// sends the set to native only when it changed. On iOS an interactive pane's
// glass takes the touch itself, so Apple's press response plays; native
// reports the touch back and the host re-injects it into Flutter's pointer
// pipeline under [cloudyGlassPointerDevice], so the control under the point
// sees an ordinary press. macOS reports and re-injects the same way, but
// there the Flutter content painted above the glass takes the click itself
// (see [_GlassPaneGate]). The glass stays untinted on both OSes and each
// pane paints the web tint over it in Flutter (iOS's native tintColor
// rendered the light tints blue-violet over dark content); on iOS the tint
// and the content ride Apple's press swell together ([CloudyGlassSwell]).
import 'dart:async';

import 'package:cloudy_xui/src/glass_swell.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The pointer device id every re-injected glass event carries.
const int cloudyGlassPointerDevice = 0x676C6173;

const String _viewType = 'cloudy_xui/glass';

/// The longest the first frame waits for the glass probe, and again for a
/// glass host's native view: a channel that never answers shows the app after
/// this instead of blanking it.
const Duration _firstFrameHoldLimit = Duration(milliseconds: 500);

/// Defers Flutter's first frame until [release] or [_firstFrameHoldLimit],
/// whichever comes first. A hold taken after the first frame went out changes
/// nothing.
final class _FirstFrameHold {
  /// Defers the first frame now.
  // ignore: unnecessary_type_name_in_constructor
  _FirstFrameHold() {
    WidgetsBinding.instance.deferFirstFrame();
    _timer = Timer(_firstFrameHoldLimit, release);
  }

  Timer? _timer;

  void release() {
    final timer = _timer;
    if (timer == null) return;
    _timer = null;
    timer.cancel();
    WidgetsBinding.instance.allowFirstFrame();
  }
}

/// Whether native glass is on: an Apple platform whose OS ships Liquid Glass
/// (iOS / macOS 26+) with Reduce Transparency off. Every other platform reads
/// false without a channel call. A Reduce Transparency flip notifies, so every
/// live host swaps between glass and tonal in place.
final class CloudyGlassSupport extends ChangeNotifier
    implements ValueListenable<bool> {
  /// Probes the platform on first use, Apple platforms only.
  // ignore: unnecessary_type_name_in_constructor
  CloudyGlassSupport._() {
    if (!_apple) return;
    final hold = _hold = _FirstFrameHold();
    unawaited(_probe().whenComplete(hold.release));
  }

  // Holds the app's first frame until the probe answers, so a glass-capable
  // device never shows a frame of the tonal fallback first.
  _FirstFrameHold? _hold;

  static CloudyGlassSupport? _instance;

  /// The process-wide support state; the OS flag it mirrors is global.
  // A process-wide singleton, so a getter and not a constructor.
  // ignore: prefer_constructors_over_static_methods
  static CloudyGlassSupport get instance =>
      _instance ??= CloudyGlassSupport._();

  /// Drops the probed state, so the next [instance] probes afresh.
  ///
  /// Completes once the flag's stream subscription has cancelled, so a test
  /// awaiting it can remove the channel's fake afterwards.
  @visibleForTesting
  static Future<void> debugReset() async {
    _instance?._hold?.release();
    final subscription = _instance?._subscription;
    _instance = null;
    await subscription?.cancel();
  }

  static const MethodChannel _channel = MethodChannel('cloudy_xui');
  static const EventChannel _transparency = EventChannel(
    'cloudy_xui/reduce_transparency',
  );

  static bool get _apple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool _available = false;
  bool _reduceTransparency = false;
  // Held for the process, the OS flag outliving every host; debugReset
  // cancels it.
  // ignore: cancel_subscriptions
  StreamSubscription<Object?>? _subscription;

  @override
  bool get value => _available && !_reduceTransparency;

  /// Whether the OS ships Liquid Glass (iOS / macOS 26+), whatever Reduce
  /// Transparency says: Apple's own bars stay native and handle it themselves.
  bool get available => _available;

  Future<void> _probe() async {
    final Object? reply;
    try {
      reply = await _channel.invokeMethod<Object?>('glassSupport');
    } on Exception catch (error, stack) {
      _report(
        error,
        stack,
        'while probing native glass support; the glass surfaces stay tonal',
      );
      return;
    }
    switch (reply) {
      case {
        'available': final bool available,
        'reduceTransparency': final bool reduce,
      }:
        _available = available;
        _reduceTransparency = reduce;
      default:
        _report(
          FormatException('glassSupport replied ${reply.runtimeType}: $reply'),
          StackTrace.current,
          'while reading the native glass support reply; the glass surfaces '
          'stay tonal',
        );
        return;
    }
    if (!_available) return;
    notifyListeners();
    _subscription = _transparency.receiveBroadcastStream().listen(
      (flag) {
        if (flag is! bool) {
          _report(
            FormatException('reduce_transparency sent $flag'),
            StackTrace.current,
            'while reading a Reduce Transparency change; the last flag stays',
          );
          return;
        }
        if (flag == _reduceTransparency) return;
        _reduceTransparency = flag;
        notifyListeners();
      },
      onError: (Object error, StackTrace stack) => _report(
        error,
        stack,
        'while listening for Reduce Transparency; the last flag stays',
      ),
    );
  }

  static void _report(Object error, StackTrace stack, String context) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'cloudy_xui',
        context: ErrorDescription(context),
      ),
    );
  }
}

/// Which web material a pane wears: its tint and its own tone.
enum CloudyGlassMaterial {
  /// A bar: the page held still (`--glass-bar-tint`, ground `--bg`).
  bar,

  /// A floating panel (`--glass-tint`, ground `--surface-1`).
  panel;

  /// The web tint over the glass.
  Color tint(CloudyPalette p) => switch (this) {
    bar => p.glassBarTint,
    panel => p.glassTint,
  };

  /// The surface's own tone: what a tint inside it mixes onto.
  Color ground(CloudyPalette p) => switch (this) {
    bar => p.bg,
    panel => p.surface1,
  };

  /// The tonal surface's shadow: a panel floats (`.popover` and `.modal`
  /// carry `--elev-float`, kept under reduced transparency), a bar has none.
  /// Native glass draws its own.
  List<BoxShadow>? tonalShadow(CloudyPalette p) => switch (this) {
    bar => null,
    panel => p.elevFloat,
  };
}

enum _ShapeKind { capsule, radius, concentric, corners }

/// One corner of a [CloudyGlassShape.corners] shape.
@immutable
final class CloudyGlassCorner {
  /// A fixed corner [radius].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassCorner.fixed(this.radius)
    : concentric = false,
      minimum = null,
      inset = null,
      scale = 1;

  /// A corner concentric with the container's (iOS), never under [minimum]:
  /// native resolves it, and [fallback] stands in until it has. With an
  /// [inset], native resolves the radius a corner [inset] in from the
  /// container's would take, wherever the pane stands, and applies it times
  /// [scale]: a sheet's bottom corner holding its floating value and fading
  /// it to square as the sheet goes flush.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassCorner.concentric({
    required double fallback,
    this.minimum,
    this.inset,
    this.scale = 1,
  }) : radius = fallback,
       concentric = true;

  /// The fixed radius, or the concentric corner's stand-in.
  final double radius;

  /// Whether native resolves the corner against its container's.
  final bool concentric;

  /// A concentric corner's floor; null for none.
  final double? minimum;

  /// The inset a concentric corner resolves at; null resolves at the pane's
  /// own place.
  final double? inset;

  /// What the radius resolved at [inset] is multiplied by.
  final double scale;

  Map<String, Object?> _encode() => {
    'radius': radius,
    'concentric': concentric,
    'minimum': ?minimum,
    if (inset != null) ...{'inset': inset, 'scale': scale},
  };

  @override
  bool operator ==(Object other) =>
      other is CloudyGlassCorner &&
      other.radius == radius &&
      other.concentric == concentric &&
      other.minimum == minimum &&
      other.inset == inset &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(radius, concentric, minimum, inset, scale);
}

/// A pane's native corner shape.
@immutable
final class CloudyGlassShape {
  /// Fully rounded ends: half the shorter side.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.capsule()
    : _kind = _ShapeKind.capsule,
      radius = 0,
      topLeft = null,
      topRight = null,
      bottomLeft = null,
      bottomRight = null;

  /// A fixed corner [radius].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.radius(this.radius)
    : _kind = _ShapeKind.radius,
      topLeft = null,
      topRight = null,
      bottomLeft = null,
      bottomRight = null;

  /// Corners concentric with the container's (iOS); macOS has no concentric
  /// glass corner, so it takes [fallback], as the tint does until native
  /// resolves the corners.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.concentric({required double fallback})
    : _kind = _ShapeKind.concentric,
      radius = fallback,
      topLeft = null,
      topRight = null,
      bottomLeft = null,
      bottomRight = null;

  /// One shape per corner (iOS): a sheet's fixed top beside its concentric
  /// bottom. macOS glass takes one radius, so it takes only four equal fixed
  /// corners.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.corners({
    required CloudyGlassCorner this.topLeft,
    required CloudyGlassCorner this.topRight,
    required CloudyGlassCorner this.bottomLeft,
    required CloudyGlassCorner this.bottomRight,
  }) : _kind = _ShapeKind.corners,
       radius = 0;

  final _ShapeKind _kind;

  /// The fixed radius, or the concentric shape's macOS fallback; 0 for a
  /// capsule and for a per-corner shape.
  final double radius;

  /// A per-corner shape's top-left corner; null for every other shape.
  final CloudyGlassCorner? topLeft;

  /// A per-corner shape's top-right corner.
  final CloudyGlassCorner? topRight;

  /// A per-corner shape's bottom-left corner.
  final CloudyGlassCorner? bottomLeft;

  /// A per-corner shape's bottom-right corner.
  final CloudyGlassCorner? bottomRight;

  /// The four corners, top left, top right, bottom left, bottom right; null
  /// for a capsule.
  List<CloudyGlassCorner>? get _corners => switch (_kind) {
    _ShapeKind.capsule => null,
    _ShapeKind.radius => List.filled(4, CloudyGlassCorner.fixed(radius)),
    _ShapeKind.concentric => List.filled(
      4,
      CloudyGlassCorner.concentric(fallback: radius),
    ),
    _ShapeKind.corners => [topLeft!, topRight!, bottomLeft!, bottomRight!],
  };

  /// The corner radius a [size] pane paints with off iOS.
  double cornerFor(Size size) => switch (_kind) {
    _ShapeKind.capsule => size.shortestSide / 2,
    _ShapeKind.corners => topLeft!.radius,
    _ => radius,
  };

  /// The four radii the tint and the clip follow: each concentric corner at
  /// the radius native [resolved] it to, else at its stand-in. Null for a
  /// capsule.
  BorderRadius? _radii(List<double>? resolved) {
    final corners = _corners;
    if (corners == null) return null;
    Radius at(int i) => Radius.circular(
      corners[i].concentric && resolved != null
          ? resolved[i]
          : corners[i].radius,
    );
    return BorderRadius.only(
      topLeft: at(0),
      topRight: at(1),
      bottomLeft: at(2),
      bottomRight: at(3),
    );
  }

  /// The outline the pane's tint fills.
  ShapeBorder _tintBorder(List<double>? resolved) => switch (_radii(resolved)) {
    null => const StadiumBorder(),
    final radii => RoundedRectangleBorder(borderRadius: radii),
  };

  /// [child] clipped to the outline the tint fills.
  Widget _clip(Widget child, List<double>? resolved) =>
      switch (_radii(resolved)) {
        null => ClipPath.shape(shape: const StadiumBorder(), child: child),
        final radii => ClipRRect(borderRadius: radii, child: child),
      };

  /// The outline a [rect] pane takes hits in.
  RRect _rrect(Rect rect, List<double>? resolved) => switch (_radii(resolved)) {
    null => RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.shortestSide / 2),
    ),
    final radii => radii.toRRect(rect),
  };

  Map<String, Object?> _encode(Size size) => {
    'shape': _kind.name,
    'radius': cornerFor(size),
    if (_kind == _ShapeKind.corners)
      'corners': [for (final c in _corners!) c._encode()],
  };

  @override
  bool operator ==(Object other) =>
      other is CloudyGlassShape &&
      other._kind == _kind &&
      other.radius == radius &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomLeft == bottomLeft &&
      other.bottomRight == bottomRight;

  @override
  int get hashCode =>
      Object.hash(_kind, radius, topLeft, topRight, bottomLeft, bottomRight);
}

/// The palette a glass surface's subtree reads (the web glass block): the dim
/// text steps, danger and disabled re-floored, the quiet fill and the accent
/// line mixed opaque onto the surface's own [ground], the glass icon dim, and
/// [ground] as the tint ground and the glass ground.
CloudyPalette cloudyGlassPalette(CloudyPalette p, Color ground) => p.copyWith(
  text3: p.glassDim,
  text4: p.glassDim,
  textPlaceholder: p.glassDim,
  textDisabled: p.glassDisabled,
  danger: p.glassDanger,
  dangerText: p.glassDangerText,
  accentQuiet: CloudyMix.glassQuiet(p, ground),
  accentLine: CloudyMix.glassLine(p, ground),
  iconDim: CloudyIconDim.glass,
  tintGround: ground,
  glassGround: ground,
);

/// Whether [context] paints inside a [CloudyGlassHost]'s surface: a host
/// above it in the element tree holds it, unless an [OverlayPortal] between
/// the two lifts it into an [Overlay] that sits above that host (a panel
/// opened from a glass bar inherits the bar's scope but paints beside it).
bool cloudyGlassNested(BuildContext context) {
  final chain = <Element>[context as Element];
  context.visitAncestorElements((element) {
    chain.add(element);
    return true;
  });
  var i = 1;
  while (i < chain.length) {
    final widget = chain[i].widget;
    if (widget is _GlassHostScope) return true;
    // The portal's render widget holds two children: the regular one with
    // no slot, the overlay child slotted at its overlay location. Coming up
    // from the overlay child, every host short of the target Overlay is
    // painted beside, not around.
    if (widget is OverlayPortal && i >= 2 && chain[i - 2].slot != null) {
      final root = widget.overlayLocation == OverlayChildLocation.rootOverlay;
      var target = -1;
      for (var j = i + 1; j < chain.length; j++) {
        if (chain[j].widget is! Overlay) continue;
        target = j;
        if (!root) break;
      }
      if (target < 0) return false;
      i = target + 1;
      continue;
    }
    i++;
  }
  return false;
}

/// One native glass container: every [CloudyGlassPane] below it becomes one
/// glass child of a single platform view, grouped with [spacing]. Off glass
/// it adds nothing and each pane paints its tonal surface; its content
/// takes the host's own constraints either way.
class CloudyGlassHost extends StatefulWidget {
  /// Constructs a [CloudyGlassHost].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassHost({
    required this.child,
    super.key,
    this.spacing = 0,
    this.tonal = false,
  });

  /// The distance at which Apple's container starts merging its panes.
  final double spacing;

  /// Holds every pane below it on its tonal surface and never mounts the
  /// native view: a surface that must not join glass where it stands.
  final bool tonal;

  /// The surface's content; its panes may sit anywhere inside it.
  final Widget child;

  @override
  State<CloudyGlassHost> createState() => _CloudyGlassHostState();
}

@immutable
class _PaneSpec {
  /// Constructs one pane's measured spec.
  // ignore: unnecessary_type_name_in_constructor
  const _PaneSpec({
    required this.id,
    required this.rect,
    required this.shape,
    required this.interactive,
  });

  final int id;
  final Rect rect;
  final CloudyGlassShape shape;
  final bool interactive;

  RRect get rrect => shape._rrect(rect, null);

  Map<String, Object?> encode() => {
    'id': id,
    'x': rect.left,
    'y': rect.top,
    'w': rect.width,
    'h': rect.height,
    ...shape._encode(rect.size),
    'interactive': interactive,
  };

  @override
  bool operator ==(Object other) =>
      other is _PaneSpec &&
      other.id == id &&
      other.rect == rect &&
      other.shape == shape &&
      other.interactive == interactive;

  @override
  int get hashCode => Object.hash(id, rect, shape, interactive);
}

/// The re-injection state every gate reads while a hit test runs.
abstract final class _GlassInput {
  /// True only while a host's re-injected event runs through
  /// [GestureBinding.handlePointerEvent]; a down event's hit test runs
  /// synchronously inside it, so the flag marks exactly that event.
  static bool injecting = false;

  static int _nextPointer = 1 << 30;

  static int nextPointer() => _nextPointer++;
}

class _ActivePointer {
  /// Constructs an active re-injected pointer.
  // ignore: unnecessary_type_name_in_constructor
  _ActivePointer(this.pointer, this.position);

  final int pointer;
  Offset position;
}

class _CloudyGlassHostState extends State<CloudyGlassHost> {
  final Map<int, _CloudyGlassPaneState> _panes = {};
  // Each concentric pane's corners as native resolved them, by pane id.
  final Map<int, List<double>> _resolved = {};
  int _nextPaneId = 0;
  List<_PaneSpec> _specs = const [];
  List<_PaneSpec>? _sent;
  double? _sentSpacing;
  MethodChannel? _channel;
  bool _measureScheduled = false;
  // Active re-injected pointers, keyed by the native touch id.
  final Map<int, _ActivePointer> _pointers = {};
  int? _hoverPointer;

  // The instance this host listens to, held so dispose never creates one.
  late final CloudyGlassSupport _support;

  bool get _glass => !widget.tonal && _support.value;

  bool get _macOS => defaultTargetPlatform == TargetPlatform.macOS;

  bool get _iOS => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    _holdForView();
  }

  // Holds the first frame until this host's native view exists, so the first
  // frame on glass never shows its panes bare.
  _FirstFrameHold? _viewHold;

  void _holdForView() {
    if (!_glass || _channel != null || _viewHold != null) return;
    if (WidgetsBinding.instance.firstFrameRasterized) return;
    _viewHold = _FirstFrameHold();
  }

  void _releaseViewHold() {
    _viewHold?.release();
    _viewHold = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.tonal && cloudyGlassNested(context)) {
      throw FlutterError(
        'CloudyGlassHost inside another CloudyGlassHost.\n'
        'Glass never nests: place the inner surface beside the outer host, '
        'or make it a pane of it.',
      );
    }
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    _releaseViewHold();
    _closeChannel();
    super.dispose();
  }

  void _onSupport() {
    _onGlassChanged();
    setState(() {});
  }

  void _onGlassChanged() {
    if (_glass) {
      _holdForView();
    } else {
      _releasePointers();
      _releaseViewHold();
      _closeChannel();
    }
  }

  /// Ends every re-injected pointer still down or hovering, so a control
  /// pressed when glass turns off lets go instead of staying pressed.
  void _releasePointers() {
    for (final touch in [..._pointers.keys]) {
      _inject('cancel', touch, Offset.zero);
    }
    if (_hoverPointer != null) _inject('exit', 0, Offset.zero);
  }

  void _closeChannel() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _sent = null;
    _sentSpacing = null;
    _resolved.clear();
    _pointers.clear();
    _hoverPointer = null;
  }

  int _register(_CloudyGlassPaneState pane) {
    final id = _nextPaneId++;
    _panes[id] = pane;
    scheduleMeasure();
    return id;
  }

  void _unregister(int id) {
    _panes.remove(id);
    _resolved.remove(id);
    scheduleMeasure();
  }

  /// Measures every pane after this frame; sends only what changed.
  void scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measure();
    }, debugLabel: 'CloudyGlassHost.measure');
  }

  void _measure() {
    if (!mounted || !_glass) return;
    final host = context.findRenderObject();
    if (host is! RenderBox || !host.attached || !host.hasSize) return;
    final specs = <_PaneSpec>[];
    for (final MapEntry(key: id, value: pane) in _panes.entries) {
      final box = pane.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(host),
        Offset.zero & box.size,
      );
      specs.add(
        _PaneSpec(
          id: id,
          rect: rect,
          shape: pane.widget.shape,
          interactive: pane.widget.interactive,
        ),
      );
    }
    if (!listEquals(specs, _specs)) setState(() => _specs = specs);
    _send();
  }

  void _send() {
    final channel = _channel;
    if (channel == null) return;
    if (listEquals(_sent, _specs) && _sentSpacing == widget.spacing) return;
    _sent = _specs;
    _sentSpacing = widget.spacing;
    unawaited(
      channel
          .invokeMethod<Object?>('setPanes', {
            'spacing': widget.spacing,
            'panes': [for (final s in _specs) s.encode()],
          })
          .then(_onResolved)
          .catchError(
            (Object error, StackTrace stack) => CloudyGlassSupport._report(
              error,
              stack,
              'while sending the glass panes to their native view',
            ),
          ),
    );
  }

  /// Takes native's reply to a pane list: the radii each pane with a
  /// concentric corner resolved to (iOS), top left, top right, bottom left,
  /// bottom right, by pane id; none from a native side that resolves none.
  void _onResolved(Object? reply) {
    if (reply == null || !mounted) return;
    final radii = reply is Map ? reply['radii'] : null;
    if (radii is! Map) {
      throw FormatException('setPanes replied ${reply.runtimeType}: $reply');
    }
    for (final MapEntry(:key, :value) in radii.entries) {
      if (key is! int ||
          value is! List ||
          value.length != 4 ||
          value.any((r) => r is! num || !r.isFinite)) {
        throw FormatException('setPanes resolved pane $key to $value');
      }
      final resolved = [for (final r in value) (r as num).toDouble()];
      if (listEquals(_resolved[key], resolved)) continue;
      _resolved[key] = resolved;
      _panes[key]?._onResolved();
    }
  }

  void _onCreated(int id) {
    _closeChannel();
    _channel = MethodChannel('$_viewType/$id')..setMethodCallHandler(_onNative);
    _send();
    scheduleMeasure();
    _releaseViewHold();
  }

  Future<Object?> _onNative(MethodCall call) async {
    if (call.method != 'pointer') {
      throw MissingPluginException('no glass host method ${call.method}');
    }
    switch (call.arguments) {
      case {
        'phase': final String phase,
        'id': int _,
        'touch': final int touch,
        'x': final double x,
        'y': final double y,
      }:
        _inject(phase, touch, Offset(x, y));
      default:
        throw ArgumentError.value(
          call.arguments,
          'pointer',
          'expected {phase: String, id: int, touch: int, x: double, y: double}',
        );
    }
    return null;
  }

  /// Re-injects one native [phase] of the native [touch] (its own stable id,
  /// so two fingers on one pane are two pointers) at host-[local].
  void _inject(String phase, int touch, Offset local) {
    final host = context.findRenderObject();
    if (!mounted || host is! RenderBox || !host.attached) return;
    final global = host.localToGlobal(local);
    final viewId = View.of(context).viewId;
    final kind = _macOS ? PointerDeviceKind.mouse : PointerDeviceKind.touch;
    final buttons = _macOS ? kPrimaryMouseButton : kPrimaryButton;
    final active = _pointers[touch];
    final PointerEvent event;
    switch (phase) {
      case 'down':
        if (active != null) return;
        final pointer = _GlassInput.nextPointer();
        _pointers[touch] = _ActivePointer(pointer, global);
        event = PointerDownEvent(
          viewId: viewId,
          pointer: pointer,
          device: cloudyGlassPointerDevice,
          kind: kind,
          buttons: buttons,
          position: global,
        );
      case 'move':
        if (active == null) return;
        event = PointerMoveEvent(
          viewId: viewId,
          pointer: active.pointer,
          device: cloudyGlassPointerDevice,
          kind: kind,
          buttons: buttons,
          position: global,
          delta: global - active.position,
        );
        active.position = global;
      case 'up':
        if (active == null) return;
        _pointers.remove(touch);
        event = PointerUpEvent(
          viewId: viewId,
          pointer: active.pointer,
          device: cloudyGlassPointerDevice,
          kind: kind,
          position: global,
        );
      case 'cancel':
        if (active == null) return;
        _pointers.remove(touch);
        event = PointerCancelEvent(
          viewId: viewId,
          pointer: active.pointer,
          device: cloudyGlassPointerDevice,
          kind: kind,
          position: active.position,
        );
      case 'hover':
        if (!_macOS) return;
        event = PointerHoverEvent(
          viewId: viewId,
          pointer: _hoverPointer ??= _GlassInput.nextPointer(),
          device: cloudyGlassPointerDevice,
          kind: kind,
          position: global,
        );
      case 'exit':
        if (!_macOS || _hoverPointer == null) return;
        event = PointerRemovedEvent(
          viewId: viewId,
          pointer: _hoverPointer!,
          device: cloudyGlassPointerDevice,
          kind: kind,
          position: global,
        );
        _hoverPointer = null;
      default:
        throw ArgumentError.value(phase, 'phase', 'not a glass pointer phase');
    }
    _GlassInput.injecting = true;
    try {
      GestureBinding.instance.handlePointerEvent(event);
    } finally {
      _GlassInput.injecting = false;
    }
  }

  @override
  void didUpdateWidget(CloudyGlassHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tonal != widget.tonal) _onGlassChanged();
    if (oldWidget.spacing != widget.spacing) scheduleMeasure();
  }

  Widget _platformView() {
    if (_macOS) {
      return AppKitView(viewType: _viewType, onPlatformViewCreated: _onCreated);
    }
    return UiKitView(
      viewType: _viewType,
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      // The spike's measured policy: the glass sees the whole touch, so its
      // press response plays while Flutter still owns the hit test.
      gestureBlockingPolicy:
          UiKitViewGestureBlockingPolicy.waitUntilTouchesEnded,
      onPlatformViewCreated: _onCreated,
    );
  }

  @override
  Widget build(BuildContext context) {
    final glass = _glass;
    if (glass) scheduleMeasure();
    return _GlassHostScope(
      host: this,
      glass: glass,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (glass)
            Positioned.fill(
              child: _GlassViewGate(specs: _specs, child: _platformView()),
            ),
          KeyedSubtree(key: const ValueKey('content'), child: widget.child),
        ],
      ),
    );
  }
}

class _GlassHostScope extends InheritedWidget {
  /// Constructs the host scope.
  // ignore: unnecessary_type_name_in_constructor
  const _GlassHostScope({
    required this.host,
    required this.glass,
    required super.child,
  });

  final _CloudyGlassHostState host;
  final bool glass;

  static _GlassHostScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_GlassHostScope>();
    if (scope == null) {
      throw FlutterError(
        'CloudyGlassPane has no CloudyGlassHost above it.\n'
        'Wrap the surface holding the pane in a CloudyGlassHost: the host owns '
        'the one native view every pane below it joins.',
      );
    }
    return scope;
  }

  @override
  bool updateShouldNotify(_GlassHostScope oldWidget) =>
      oldWidget.glass != glass || oldWidget.host != host;
}

/// Admits a real pointer only inside an interactive pane, where the platform
/// view's recognizer hands the touch to native glass; never a re-injected one.
class _GlassViewGate extends SingleChildRenderObjectWidget {
  /// Constructs the view gate.
  // ignore: unnecessary_type_name_in_constructor
  const _GlassViewGate({required this.specs, required super.child});

  final List<_PaneSpec> specs;

  @override
  _RenderGlassViewGate createRenderObject(BuildContext context) =>
      _RenderGlassViewGate(specs);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGlassViewGate renderObject,
  ) => renderObject.specs = specs;
}

class _RenderGlassViewGate extends RenderProxyBox {
  /// Constructs the view gate's render object.
  // ignore: unnecessary_type_name_in_constructor
  _RenderGlassViewGate(this.specs);

  List<_PaneSpec> specs;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_GlassInput.injecting) return false;
    final inside = specs.any(
      (s) => s.interactive && s.rrect.contains(position),
    );
    if (!inside) return false;
    return super.hitTest(result, position: position);
  }
}

/// One glass pane of the [CloudyGlassHost] above it. On glass it paints the
/// web tint over the untinted glass in its [shape], in the host's content
/// subtree, a later sibling of the platform view, the form measured to
/// composite above it (an overlay nested beside the view did not); no
/// `--glass-edge`, since Apple's material draws its own rim; its subtree
/// reads [cloudyGlassPalette]; an [interactive] pane's tint and content ride
/// Apple's press swell on iOS. Off glass it paints [tonal] on [tonalRadius]
/// with [tonalBorder] and re-floors nothing. A [clip] pane clips its content
/// to whichever outline it paints (the web's `overflow: hidden`): the native
/// pane rounds its own material but never the Flutter content above it.
class CloudyGlassPane extends StatefulWidget {
  /// Constructs a [CloudyGlassPane].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassPane({
    required this.material,
    required this.shape,
    required this.tonal,
    required this.tonalRadius,
    required this.child,
    super.key,
    this.tonalBorder,
    this.interactive = false,
    this.tint,
    this.clip = false,
    this.veil = 0,
  });

  /// The web material: its tint and its ground.
  final CloudyGlassMaterial material;

  /// The native corner shape on glass.
  final CloudyGlassShape shape;

  /// The opaque surface off glass.
  final Color tonal;

  /// The web's radius for this surface off glass.
  final BorderRadius tonalRadius;

  /// The web's hairline off glass, where the web draws one.
  final BoxBorder? tonalBorder;

  /// Whether the glass takes the touch and plays Apple's press response; the
  /// control under the point then fires from the re-injected press.
  final bool interactive;

  /// The tint over this pane's glass in place of [material]'s: a glass bar's
  /// one filled CTA tints its glass sapphire.
  final Color? tint;

  /// Whether the content clips to the pane's outline: [shape] on glass,
  /// [tonalRadius] off it.
  final bool clip;

  /// How much of [tonal] lies opaque over the glass tint, 0 to 1: a sheet
  /// going opaque toward its full stop, as Apple's does. Off glass the pane
  /// is [tonal] already.
  final double veil;

  /// The pane's content.
  final Widget child;

  @override
  State<CloudyGlassPane> createState() => _CloudyGlassPaneState();
}

class _CloudyGlassPaneState extends State<CloudyGlassPane> {
  _CloudyGlassHostState? _host;
  int _id = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = _GlassHostScope.of(context).host;
    if (host == _host) return;
    _host?._unregister(_id);
    _host = host;
    _id = host._register(this);
  }

  @override
  void didUpdateWidget(CloudyGlassPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape != widget.shape ||
        oldWidget.interactive != widget.interactive ||
        oldWidget.material != widget.material) {
      _host?.scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _host?._unregister(_id);
    super.dispose();
  }

  void _onResolved() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final glass = _GlassHostScope.of(context).glass;
    final theme = Theme.of(context);
    final p = CloudyTokens.of(context).palette;
    final resolved = _host!._resolved[_id];
    final tint = widget.tint ?? widget.material.tint(p);
    return _GlassPaneGate(
      blocking: glass && widget.interactive && _host!._iOS,
      onPaint: _host!.scheduleMeasure,
      // Inside the gate, so the measured box stays at rest size while the
      // swell scales what paints.
      child: CloudyGlassSwell(
        enabled: glass && widget.interactive,
        child: DecoratedBox(
          decoration: glass
              ? ShapeDecoration(
                  color: widget.veil <= 0
                      ? tint
                      : Color.alphaBlend(
                          widget.tonal.withValues(
                            alpha: widget.veil.clamp(0, 1),
                          ),
                          tint,
                        ),
                  shape: widget.shape._tintBorder(resolved),
                )
              : BoxDecoration(
                  color: widget.tonal,
                  borderRadius: widget.tonalRadius,
                  border: widget.tonalBorder,
                  boxShadow: widget.material.tonalShadow(p),
                ),
          child: Theme(
            data: glass
                ? cloudyThemeWithPalette(
                    theme,
                    cloudyGlassPalette(p, widget.material.ground(p)),
                  )
                : theme,
            child: !widget.clip
                ? widget.child
                : glass
                ? widget.shape._clip(widget.child, resolved)
                : ClipRRect(
                    borderRadius: widget.tonalRadius,
                    child: widget.child,
                  ),
          ),
        ),
      ),
    );
  }
}

/// While [blocking] (iOS glass on, an interactive pane), refuses every real
/// pointer, so the platform view below takes it and native glass gets the
/// touch (a Flutter hit above the view blocks native from the touch), and
/// admits the host's re-injected ones. macOS blocks nothing: Flutter 3.47
/// makes the Flutter content painted above a platform view (the macOS tint,
/// the pane's own content) the platform-view wrapper's hit-test ignore region
/// (FlutterMutatorView), so a click on macOS glass lands on Flutter itself
/// while the glass alone still resolves the hit (measured on macOS 27.0.1).
/// Reports each paint to the host, which re-measures the panes after the
/// frame.
class _GlassPaneGate extends SingleChildRenderObjectWidget {
  /// Constructs the pane gate.
  // ignore: unnecessary_type_name_in_constructor
  const _GlassPaneGate({
    required this.blocking,
    required this.onPaint,
    required super.child,
  });

  final bool blocking;
  final VoidCallback onPaint;

  @override
  _RenderGlassPaneGate createRenderObject(BuildContext context) =>
      _RenderGlassPaneGate(blocking: blocking, onPaint: onPaint);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGlassPaneGate renderObject,
  ) {
    renderObject
      ..blocking = blocking
      ..onPaint = onPaint;
  }
}

class _RenderGlassPaneGate extends RenderProxyBox {
  /// Constructs the pane gate's render object.
  // ignore: unnecessary_type_name_in_constructor
  _RenderGlassPaneGate({required this.blocking, required this.onPaint});

  bool blocking;
  VoidCallback onPaint;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (blocking && !_GlassInput.injecting) return false;
    return super.hitTest(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onPaint();
  }
}
