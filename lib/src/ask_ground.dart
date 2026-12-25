// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tones in the question card and the permission card: a ground, a tile
// somebody presses and an ink, each of which glides when it changes. Nothing
// is built for it and nothing laid out. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A ground whose tone and corners follow [color] and [corners].
///
/// By [CloudyAskGround.pressed] it is the ground of a pressable part whose
/// look changes, or that stops being one: it takes over at the very place, size
/// and tone the press left it in, so the finger's last give is not cut off.
class CloudyAskGround extends StatefulWidget {
  /// Paints [color] under [child].
  const CloudyAskGround({
    required this.color,
    required Widget this.child,
    super.key,
    this.corners = CloudyRadii.allBlock,
    this.under = 0,
    this.says,
  }) : live = false,
       builder = null;

  /// Paints [color] under what [builder] builds, while the pressable in it does
  /// not: it is told whether the pressable has to.
  const CloudyAskGround.pressed({
    required this.color,
    required this.corners,
    required this.live,
    // Named by the type it has.
    // ignore: avoid_positional_boolean_parameters
    required Widget Function(BuildContext context, bool draws) this.builder,
    super.key,
    this.says,
  }) : child = null,
       under = 0;

  /// The tone; a clear one for no ground.
  final Color color;

  /// What [color] says in any theme. While the theme itself moves, only another
  /// one of these is a change to glide after.
  final Object? says;

  /// The corners.
  final BorderRadius corners;

  /// How far it reaches up under what stands over it, at most by its own
  /// height: behind the round corners of a part it belongs to.
  final double under;

  /// Whether the pressable in it draws the ground, as soon as [color] has
  /// arrived. That one holds a [CloudyAskPressed].
  final bool live;

  /// Builds what lies on it.
  // ignore: avoid_positional_boolean_parameters
  final Widget Function(BuildContext context, bool draws)? builder;

  /// What lies on it.
  final Widget? child;

  @override
  State<CloudyAskGround> createState() => _CloudyAskGroundState();
}

class _CloudyAskGroundState extends State<CloudyAskGround>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _way = CloudyGlide(vsync: this, value: 1);
  late Color _from = widget.color;
  late BorderRadius _corners = widget.corners;
  CloudyPalette? _palette;
  CloudyOpener? _pressed;

  // Whether the pressable draws the ground now, and whether it was told to in
  // the last build: a change can come in the very frame a tone arrives in.
  late bool _live = widget.live;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _way.addListener(_arrived);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _palette = CloudyTokens.of(context).palette;
  }

  void _arrived() {
    if (_way.value == 1 && widget.live && !_live) setState(() => _live = true);
  }

  Color _mix(Color to, double way) =>
      cloudyOklabLerp(_from, to, way, _palette!.declared);

  Color get _now => _mix(widget.color, _way.value.clamp(0.0, 1.0));

  @override
  void didUpdateWidget(CloudyAskGround oldWidget) {
    super.didUpdateWidget(oldWidget);
    final palette = CloudyTokens.of(context).palette;
    final dressed =
        !identical(palette, _palette) && oldWidget.says == widget.says;
    _palette = palette;
    final stays = oldWidget.color == widget.color;
    // A theme on its way to another moves every tone by itself; a glide after
    // each of its steps would trail behind the words.
    if (dressed || stays && oldWidget.corners == widget.corners) {
      if (_way.value == 1) {
        _from = widget.color;
        _corners = widget.corners;
        _live = widget.live;
      }
      return;
    }
    final leaves = _told;
    _live = false;
    final way = _way.value.clamp(0.0, 1.0);
    final box = _pressed?.box;
    if (leaves && box != null && box.hasSize) {
      _from = _pressed!.fill;
      // Under the finger it had let go of its neighbours.
      _corners = _pressed!.look.width < box.size.width - 0.5
          ? CloudyRadii.allNested
          : oldWidget.corners;
    } else {
      _from = _mix(oldWidget.color, way);
      _corners = BorderRadius.lerp(_corners, oldWidget.corners, way)!;
    }
    _way
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GroundPainter(this),
    child: _GroundScope(
      state: this,
      child: widget.child ?? widget.builder!(context, _told = _live),
    ),
  );
}

class _GroundScope extends InheritedWidget {
  const _GroundScope({required this.state, required super.child});

  final _CloudyAskGroundState state;

  @override
  bool updateShouldNotify(_GroundScope oldWidget) => false;
}

/// Marks the content of the pressable a [CloudyAskGround] takes over from.
class CloudyAskPressed extends StatelessWidget {
  /// Marks [child].
  const CloudyAskPressed({required this.child, super.key});

  /// The pressable's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    context.getInheritedWidgetOfExactType<_GroundScope>()?.state._pressed =
        context.dependOnInheritedWidgetOfExactType<CloudyOpenerScope>()?.opener;
    return child;
  }
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.state)
    : color = state.widget.color,
      corners = state.widget.corners,
      live = state._live,
      super(repaint: state._way);

  final _CloudyAskGroundState state;
  final Color color;
  final BorderRadius corners;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    if (live) return;
    final fill = state._now;
    if (fill.a == 0) return;
    final pressed = state._pressed;
    final box = pressed?.box;
    final under = state.widget.under.clamp(0.0, size.height);
    final look = box != null && box.attached && box.size == size
        ? pressed!.look
        : Rect.fromLTRB(0, -under, size.width, size.height);
    canvas.drawRRect(
      BorderRadius.lerp(
        state._corners,
        corners,
        state._way.value.clamp(0.0, 1.0),
      )!.toRRect(look),
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(_GroundPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.corners != corners ||
      oldDelegate.live != live;

  @override
  bool hitTest(Offset position) => false;
}

/// The fills and the ink of something to press in a card, and what they say in
/// any theme. A clear fill is a part that cannot be pressed yet.
typedef CloudyAskTone = ({Symbol says, Color fill, Color? up, Color ink});

/// Something to press in a card whose [tone] glides when it changes, the tile
/// under its words as well as the words.
class CloudyAskTile extends StatelessWidget {
  /// Makes [child] pressable.
  const CloudyAskTile({
    required this.tone,
    required this.onPressed,
    required this.semanticLabel,
    required this.child,
    super.key,
    this.corners = CloudyRadii.allNested,
    this.toggled,
  });

  /// Its colours.
  final CloudyAskTone tone;

  /// Runs on a press.
  final VoidCallback? onPressed;

  /// What a screen reader calls it.
  final String semanticLabel;

  /// Its corners.
  final BorderRadius corners;

  /// A switch's state.
  final bool? toggled;

  /// What it shows.
  final Widget child;

  @override
  Widget build(BuildContext context) => CloudyAskGround.pressed(
    color: tone.fill,
    corners: corners,
    says: tone.says,
    live: true,
    builder: (context, draws) => CloudyPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      toggled: toggled,
      fill: draws ? tone.fill : null,
      pressedFill: tone.up,
      corners: corners,
      child: CloudyAskPressed(child: child),
    ),
  );
}

/// Words and drawings in one ink, which glides when [color] changes.
class CloudyAskInk extends StatefulWidget {
  /// Draws [child] in [color].
  const CloudyAskInk({
    required this.color,
    required this.child,
    super.key,
    this.says,
  });

  /// The ink; it covers.
  final Color color;

  /// See [CloudyAskGround.says].
  final Object? says;

  /// Words and drawings that take their colour from around them.
  final Widget child;

  @override
  State<CloudyAskInk> createState() => _CloudyAskInkState();
}

class _CloudyAskInkState extends State<CloudyAskInk>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _way = CloudyGlide(vsync: this, value: 1);
  late Color _from = widget.color;
  CloudyPalette? _palette;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _palette = CloudyTokens.of(context).palette;
  }

  Color get _now => cloudyOklabLerp(
    _from,
    widget.color,
    _way.value.clamp(0.0, 1.0),
    _palette!.declared,
  );

  @override
  void didUpdateWidget(CloudyAskInk oldWidget) {
    super.didUpdateWidget(oldWidget);
    final palette = CloudyTokens.of(context).palette;
    final dressed =
        !identical(palette, _palette) && oldWidget.says == widget.says;
    _palette = palette;
    if (dressed) {
      if (_way.value == 1) _from = widget.color;
      return;
    }
    if (oldWidget.color == widget.color) return;
    _from = cloudyOklabLerp(
      _from,
      oldWidget.color,
      _way.value.clamp(0.0, 1.0),
      palette.declared,
    );
    _way
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Inked(
    state: this,
    color: widget.color,
    child: IconTheme(
      data: IconTheme.of(context).copyWith(color: widget.color),
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(context).style.copyWith(color: widget.color),
        textAlign: DefaultTextStyle.of(context).textAlign,
        child: widget.child,
      ),
    ),
  );
}

class _Inked extends SingleChildRenderObjectWidget {
  const _Inked({
    required this.state,
    required this.color,
    required super.child,
  });

  final _CloudyAskInkState state;
  final Color color;

  @override
  _RenderInked createRenderObject(BuildContext context) => _RenderInked(state);

  @override
  void updateRenderObject(BuildContext context, _RenderInked renderObject) =>
      renderObject._changed();
}

class _RenderInked extends RenderProxyBox {
  _RenderInked(this._state);

  final _CloudyAskInkState _state;

  bool get _plain => _state._way.value == 1;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _state._way.addListener(_changed);
  }

  @override
  void detach() {
    _state._way.removeListener(_changed);
    super.detach();
  }

  void _changed() {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => !_plain;

  final LayerHandle<ColorFilterLayer> _layer = LayerHandle<ColorFilterLayer>();

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_plain) {
      _layer.layer = null;
      return super.paint(context, offset);
    }
    _layer.layer = context.pushColorFilter(
      offset,
      ColorFilter.mode(_state._now, BlendMode.srcIn),
      super.paint,
      oldLayer: _layer.layer,
    );
  }
}
