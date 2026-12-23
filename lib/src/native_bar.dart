// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ bars' Flutter side: on iOS with Liquid Glass the top bar and
// the tab bar are Apple's own UINavigationBar and UITabBar, each in a platform
// view of the plugin (`ios/.../NativeBars.swift`). Dart sends the bar as data
// and hears back what the user did and how far the bar reaches into the screen,
// which `CloudyScaffold` hands the page as padding. It also holds the
// page-colour fade a floating bar sits on. Internal.
import 'dart:async';

import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the bars and the families with a native path
/// (`native_control.dart`) are Apple's own here: iOS with Liquid Glass (26+),
/// Reduce Transparency or not, since Apple's own handle it themselves.
bool cloudyNativeApple() =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.iOS &&
    CloudyGlassSupport.instance.available;

/// How far the native bars reach into the screen from their own edges, the
/// OS inset included, as the native side last reported them; null before a
/// report.
final class CloudyBarExtents extends ChangeNotifier {
  double? _top;
  double? _bottom;

  /// The top bar's extent from the screen's top edge.
  double? get top => _top;
  set top(double? value) {
    if (value == _top) return;
    _top = value;
    notifyListeners();
  }

  /// The tab bar's extent from the screen's bottom edge.
  double? get bottom => _bottom;
  set bottom(double? value) {
    if (value == _bottom) return;
    _bottom = value;
    notifyListeners();
  }
}

/// Hands the bars below a scaffold the extents it pads the page by.
class CloudyBarExtentsScope extends InheritedWidget {
  /// Constructs a [CloudyBarExtentsScope].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarExtentsScope({
    required this.extents,
    required super.child,
    super.key,
  });

  /// The extents the bars report into.
  final CloudyBarExtents extents;

  /// The nearest scaffold's extents; null outside one.
  static CloudyBarExtents? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyBarExtentsScope>()?.extents;

  @override
  bool updateShouldNotify(CloudyBarExtentsScope oldWidget) =>
      oldWidget.extents != extents;
}

/// The fade a floating bar sits on: the page colour [color], solid from the
/// bar's screen edge through the OS [inset] (the status bar, the home
/// indicator), clear at the bar's far edge, [extent] from the screen edge;
/// solid throughout when [extent] does not pass [inset]. A press on it reaches
/// the page.
class CloudyBarFade extends StatelessWidget {
  /// Constructs a [CloudyBarFade].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarFade({
    required this.color,
    required this.inset,
    required this.extent,
    required this.bottom,
    super.key,
  });

  /// The page colour.
  final Color color;

  /// The OS inset at the bar's screen edge.
  final double inset;

  /// How far the bar reaches into the screen, [inset] included.
  final double extent;

  /// Whether the bar sits on the bottom edge (the tab bar), else the top.
  final bool bottom;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: bottom ? Alignment.bottomCenter : Alignment.topCenter,
          end: bottom ? Alignment.topCenter : Alignment.bottomCenter,
          stops: [0, if (extent > inset) inset / extent else 1, 1],
          colors: [color, color, color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// One native bar: the platform view built from [payload], an `update` sent
/// whenever [signature] changes, every native event but the extent handed
/// to [onEvent], the extent to [onExtent]. A report it cannot read goes to
/// [FlutterError.reportError] and changes nothing; an exception the app's
/// callback for an event throws goes there too.
class CloudyNativeBar extends StatefulWidget {
  /// Constructs a [CloudyNativeBar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeBar({
    required this.name,
    required this.viewType,
    required this.payload,
    required this.signature,
    required this.onEvent,
    required this.onExtent,
    super.key,
  });

  /// The bar as error text names it: `top bar`, `tab bar`.
  final String name;

  /// The plugin's view type.
  final String viewType;

  /// The whole bar as data.
  final Map<String, Object?> payload;

  /// What [payload] says, minus its image bytes: an update goes out when it
  /// changes.
  final String signature;

  /// A native event: its method and arguments. Returns the app's callback
  /// the event runs, once the bar's own response to it ran, or null for a
  /// method the bar does not know or a payload it cannot read, having done
  /// nothing.
  final VoidCallback? Function(String method, Object? arguments) onEvent;

  /// The bar's reported extent: finite and above 0.
  final ValueChanged<double> onExtent;

  @override
  State<CloudyNativeBar> createState() => CloudyNativeBarState();
}

/// The native bar's channel.
class CloudyNativeBarState extends State<CloudyNativeBar> {
  MethodChannel? _channel;
  String? _sent;

  // The payload the view is created from: the one of the first build.
  late final String _createdWith;

  @override
  void initState() {
    super.initState();
    _createdWith = widget.signature;
  }

  @override
  void didUpdateWidget(CloudyNativeBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signature != _sent) send();
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  /// Sends the current payload, if the view exists yet.
  void send() {
    final channel = _channel;
    if (channel == null) return;
    _sent = widget.signature;
    unawaited(
      channel
          .invokeMethod<void>('update', widget.payload)
          .catchError(
            (Object error, StackTrace stack) => cloudyReport(
              error,
              stack,
              'while updating the native ${widget.name}',
            ),
          ),
    );
  }

  void _onCreated(int id) {
    _channel = MethodChannel('${widget.viewType}/$id')
      ..setMethodCallHandler(_onNative);
    _sent = _createdWith;
    // The view was built from the first payload; a later one goes out now.
    if (_sent != widget.signature) send();
  }

  Future<Object?> _onNative(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      // Native reports only a laid-out bar.
      case ('extent', {'extent': final double extent})
          when extent > 0 && extent.isFinite:
        widget.onExtent(extent);
      case ('extent', _):
        _malformed(call, 'expected {extent: finite double > 0}');
      case (final String method, final Object? arguments):
        final callback =
            widget.onEvent(method, arguments) ??
            _malformed(call, 'not a ${widget.name} event');
        cloudyRunAppCallback(
          "while handling the native ${widget.name}'s $method event",
          callback,
        );
    }
    return null;
  }

  Never _malformed(MethodCall call, String expected) {
    final error = ArgumentError.value(call.arguments, call.method, expected);
    // Native sends its reports without a reply handler, so the error reply
    // alone would vanish.
    cloudyReport(
      error,
      StackTrace.current,
      "while reading the native ${widget.name}'s ${call.method} report "
      '${cloudyRepr(call.arguments)}',
    );
    throw error;
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType: widget.viewType,
      creationParams: widget.payload,
      creationParamsCodec: const StandardMessageCodec(),
      // Apple's bar takes the whole touch: its press, lens and drag.
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      onPlatformViewCreated: _onCreated,
    );
  }
}
