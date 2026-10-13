// The iOS 26+ controls' Flutter side (cloudy's ruling, 2026-10-13): on iOS
// with Liquid Glass every control with an Apple twin is Apple's own UIKit
// control, one per platform view of the plugin
// (`ios/.../NativeControls.swift`). Dart sends the control as data (its kind,
// value, range, enabled state and label, the theme's accent and brightness)
// at creation and in each `update`; native measures each kind's size at
// launch (the glass probe's reply) and reports each user change (`changed`)
// and the control's own size (`size`). Each family builds its
// native path on [CloudyNativeControl] and keeps its own path everywhere
// else. Internal.
import 'dart:async';

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const String _viewType = 'cloudy_xui/control';

/// One kind of Apple control as data: the fields Dart sends it, and the
/// value a user's change reports back.
@immutable
sealed class CloudyNativeKind<T> {
  /// Constructs a kind.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeKind();

  /// The kind native builds: its UIKit control.
  String get name;

  /// What the control shows, as the channel carries it.
  Map<String, Object?> get fields;

  /// The value a `changed` report carries; null when it is not one of this
  /// kind's.
  T? read(Object? value);
}

/// Apple's `UISwitch`.
final class CloudyNativeSwitch extends CloudyNativeKind<bool> {
  /// Constructs the switch's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSwitch({
    required this.value,
    required this.enabled,
    required this.label,
  });

  /// The switch state: true = on.
  final bool value;

  /// Whether the user can flip it.
  final bool enabled;

  /// The name VoiceOver reads.
  final String label;

  @override
  String get name => 'switch';

  @override
  Map<String, Object?> get fields => {
    'value': value,
    'enabled': enabled,
    'label': label,
  };

  @override
  bool? read(Object? value) => value is bool ? value : null;
}

/// Apple's `UISlider`.
final class CloudyNativeSlider extends CloudyNativeKind<double> {
  /// Constructs the slider's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
  });

  /// The current value, inside [min]..[max].
  final double value;

  /// The lower bound.
  final double min;

  /// The upper bound.
  final double max;

  /// Whether the user can move it.
  final bool enabled;

  @override
  String get name => 'slider';

  @override
  Map<String, Object?> get fields => {
    'value': value,
    'min': min,
    'max': max,
    'enabled': enabled,
  };

  @override
  double? read(Object? value) =>
      value is double && value.isFinite ? value : null;
}

/// Builds a family's native path where Apple's controls render
/// ([cloudyNativeApple]) and its own path everywhere else, rebuilding when
/// the glass probe answers.
class CloudyNativeSwitchover extends StatefulWidget {
  /// Constructs a [CloudyNativeSwitchover].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSwitchover({required this.builder, super.key});

  /// Builds the family, native or its own.
  final Widget Function(BuildContext context, {required bool native}) builder;

  @override
  State<CloudyNativeSwitchover> createState() => _CloudyNativeSwitchoverState();
}

class _CloudyNativeSwitchoverState extends State<CloudyNativeSwitchover> {
  late final CloudyGlassSupport _support;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    super.dispose();
  }

  void _onSupport() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, native: cloudyNativeApple());
}

/// One Apple control in its own platform view, fed [kind] as data and sized
/// to what native reports; [onChanged] hears each change the user makes on
/// it, and the control then shows whatever [kind] the app rebuilds with
/// (an app refusing the change snaps it back). The view's semantics node is
/// the control's own accessibility element; [focused] draws the package's
/// focus ring around it for the family that owns its focus.
class CloudyNativeControl<T> extends StatefulWidget {
  /// Constructs a [CloudyNativeControl].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeControl({
    required this.kind,
    required this.onChanged,
    super.key,
    this.focused = false,
  });

  /// What the control shows.
  final CloudyNativeKind<T> kind;

  /// A change the user made on the control itself.
  final ValueChanged<T>? onChanged;

  /// Whether the family holding the control has keyboard focus.
  final bool focused;

  @override
  State<CloudyNativeControl<T>> createState() => _CloudyNativeControlState<T>();
}

class _CloudyNativeControlState<T> extends State<CloudyNativeControl<T>> {
  MethodChannel? _channel;
  // The view is created from the payload of the first build.
  Map<String, Object?>? _createdWith;
  // What the control should show, and what native shows as Dart knows it.
  Map<String, Object?> _wanted = const {};
  Map<String, Object?> _shown = const {};
  CloudyControlSize? _size;
  // Holds the app's first frame until this view reports its size, when
  // native measured none for its kind at launch, so the first frame never
  // lays the control out at 0x0.
  CloudyFirstFrameHold? _hold;
  // Updates sent and not yet answered, and whether a change from native
  // arrived while one was.
  int _inFlight = 0;
  bool _crossed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_createdWith == null) {
      _size = cloudyControlSizes[widget.kind.name];
      if (_size == null && !WidgetsBinding.instance.firstFrameRasterized) {
        _hold = CloudyFirstFrameHold();
      }
    }
    _want();
  }

  @override
  void didUpdateWidget(CloudyNativeControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _want();
  }

  @override
  void dispose() {
    _hold?.release();
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _want() {
    final theme = Theme.of(context);
    _wanted = {
      'kind': widget.kind.name,
      ...widget.kind.fields,
      'tint': CloudyTokens.of(context).palette.accent.toARGB32(),
      'dark': theme.brightness == Brightness.dark,
    };
    _createdWith ??= _wanted;
    _sync();
  }

  /// Sends what the control should show, when native shows anything else.
  void _sync() {
    final channel = _channel;
    if (channel == null || mapEquals(_wanted, _shown)) return;
    _shown = _wanted;
    _inFlight++;
    unawaited(
      channel
          .invokeMethod<void>('update', _wanted)
          .catchError(
            (Object error, StackTrace stack) => _report(
              error,
              stack,
              'while updating the native ${widget.kind.name}',
            ),
          )
          .whenComplete(_landed),
    );
  }

  // An update in flight when native reported a change lands after it and
  // may set native back to a value the app no longer holds: once the last
  // update landed, send what the app holds.
  void _landed() {
    _inFlight--;
    if (_inFlight > 0 || !_crossed || !mounted) return;
    _crossed = false;
    _shown = const {};
    _sync();
  }

  void _onCreated(int id) {
    _channel = MethodChannel('$_viewType/$id')..setMethodCallHandler(_onNative);
    _shown = _createdWith!;
    _sync();
  }

  Future<Object?> _onNative(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('changed', {'value': final Object? raw})
          when widget.kind.read(raw) != null:
        final value = widget.kind.read(raw) as T;
        if (_inFlight > 0) _crossed = true;
        _shown = {..._shown, 'value': value};
        widget.onChanged?.call(value);
        // The app rebuilds with the change, or keeps its value and the
        // control snaps back to it after the frame.
        SchedulerBinding.instance
          ..addPostFrameCallback((_) {
            if (mounted) _sync();
          }, debugLabel: 'CloudyNativeControl.sync')
          ..ensureVisualUpdate();
      case ('size', final Object? raw) when cloudyControlSize(raw) != null:
        final size = cloudyControlSize(raw)!;
        cloudyControlSizes[widget.kind.name] = size;
        _hold?.release();
        _hold = null;
        if (_size != size && mounted) setState(() => _size = size);
      case ('changed' || 'size', _):
        final error = ArgumentError.value(
          call.arguments,
          call.method,
          call.method == 'changed'
              ? 'expected {value: a ${widget.kind.name} value}'
              : 'expected {width: finite double >= 0 or null, height: '
                    'finite double >= 0}',
        );
        // Native sends its reports without a reply handler, so the error
        // reply alone would vanish.
        _report(
          error,
          StackTrace.current,
          "while reading the native ${widget.kind.name}'s ${call.method} "
          'report ${cloudyRepr(call.arguments)}',
        );
        throw error;
      default:
        throw MissingPluginException('no native control method ${call.method}');
    }
    return null;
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

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final size = _size;
    return cloudyFocusRing(
      focused: widget.focused,
      accent: p.accent,
      radius: (size?.height ?? 0) / 2,
      keyline: p.bg,
      // Zero until native reports the control's size.
      child: SizedBox(
        width: size == null ? 0 : size.width ?? double.infinity,
        height: size?.height ?? 0,
        // The view's own focus node would be a second Tab stop inside the
        // family's (every other Tab landed on it on the iOS 27 simulator);
        // the family's node is the control's one stop.
        child: ExcludeFocus(
          child: UiKitView(
            viewType: _viewType,
            creationParams: _createdWith,
            creationParamsCodec: const StandardMessageCodec(),
            // A horizontal drag is the control's from the slop on (a slider's
            // thumb, a switch's knob); a vertical one scrolls the list it
            // sits in, and a tap reaches the control once nothing else wants
            // it.
            gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
              Factory<OneSequenceGestureRecognizer>(
                HorizontalDragGestureRecognizer.new,
              ),
            },
            onPlatformViewCreated: _onCreated,
          ),
        ),
      ),
    );
  }
}
