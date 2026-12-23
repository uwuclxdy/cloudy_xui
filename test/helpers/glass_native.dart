// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The fake native side of the glass plugin, shared by every test that mounts
// a glass host or a native bar: the support probe, the Reduce Transparency
// stream, the platform-view creation, each glass view's pane channel and each
// native bar's (iOS 26+'s UINavigationBar and UITabBar) channel.
import 'dart:async';

import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _support = MethodChannel('cloudy_xui');
const _transparency = EventChannel('cloudy_xui/reduce_transparency');
const _codec = StandardMethodCodec();

/// The glass hosts' native views; Apple's own controls (a CloudyButton on
/// iOS 26+) ride their own `cloudy_xui/control` views beside them.
final Finder glassViews = find.byWidgetPredicate(
  (w) => w is UiKitView && w.viewType == 'cloudy_xui/glass',
);

/// Every fake native channel one test drives, with what each one heard.
class GlassNative {
  /// Constructs the fakes for one test.
  // ignore: unnecessary_type_name_in_constructor
  GlassNative(this.tester);

  /// The test whose binary messenger the fakes sit on.
  final WidgetTester tester;

  /// The probe's reply: glass available, Reduce Transparency off.
  Map<String, Object?> support = {
    'available': true,
    'reduceTransparency': false,
  };

  /// The button's metrics the probe's reply carries under `metrics`, beside
  /// the segmented control's, as the real native's does on iOS 26+: what the
  /// iOS 27.0 simulator measured. Null leaves `metrics` out of the reply.
  Object? buttonMetrics = measuredButtonMetrics;

  /// The button's metrics as the iOS 27.0 simulator measured them, to the
  /// thousandth of a point: the package's one copy.
  static const Map<String, Object?> measuredButtonMetrics =
      cloudyMeasuredButtonMetrics;

  /// Every call the support channel heard.
  final supportCalls = <MethodCall>[];

  /// Every platform-views call (create, dispose, ...).
  final viewCalls = <MethodCall>[];

  /// Every pane list a host sent its native view.
  final setPanes = <Map<Object?, Object?>>[];

  /// The per-view channels created so far.
  final glassChannels = <String>{};

  /// Each native bar's creation params, by view type, newest last.
  final barCreated = <String, List<Map<Object?, Object?>>>{};

  /// Each native bar's `update` payloads, by view type, oldest first.
  final barUpdates = <String, List<Map<Object?, Object?>>>{};

  final _barIds = <String, int>{};

  /// Thrown back at every `setPanes` when set.
  PlatformException? setPanesError;

  /// Native's reply to each `setPanes`, from the pane list it heard: the
  /// radii a concentric pane resolved to. Null replies nothing.
  Object? Function(Map<Object?, Object?> panes)? setPanesReply;

  /// Holds the probe's reply until completed.
  Completer<void>? supportGate;

  /// Holds each view's creation until completed.
  Completer<void>? createGate;

  /// Holds each native bar's reply to an `update` it heard until completed.
  Completer<void>? updateGate;

  /// Thrown back at every `update` a native bar or control hears, when set.
  PlatformException? updateError;

  /// Native's reply to a `presentMenu`, once completed: the pick as
  /// `{index, version}` (the row's index in the rows of that version: 0 at the
  /// present, one more per `updateMenu`), or null when Apple's menu closed
  /// with no pick. Unset, the menu closes with no pick at once.
  Completer<Object?>? menuReply;

  /// Native's reply to a `presentAlert`, once completed: the picked
  /// action's index, or null when the alert closed with no pick. Unset, the
  /// alert closes with no pick at once.
  Completer<Object?>? alertReply;

  /// Thrown back at every `dismissMenu` when set.
  PlatformException? dismissMenuError;

  /// Thrown back at every `updateMenu` when set.
  PlatformException? updateMenuError;

  /// The live Reduce Transparency stream, once a listener subscribed.
  MockStreamHandlerEventSink? transparency;

  TestDefaultBinaryMessenger get _messenger =>
      tester.binding.defaultBinaryMessenger;

  /// Installs every fake; the test's tear-down removes them.
  void install() {
    _messenger.setMockMethodCallHandler(_support, (call) async {
      supportCalls.add(call);
      if (supportGate case final gate?) await gate.future;
      if (call.method == 'dismissMenu') {
        if (dismissMenuError case final error?) throw error;
      }
      if (call.method == 'updateMenu') {
        if (updateMenuError case final error?) throw error;
      }
      return switch (call.method) {
        'glassSupport' => {
          ...support,
          if (buttonMetrics case final metrics?)
            'metrics': {
              'button': metrics,
              'segmented': cloudyMeasuredSegmentedMetrics,
              'select': cloudyMeasuredSelectMetrics,
            },
        },
        'presentMenu' => await menuReply?.future,
        'presentAlert' => await alertReply?.future,
        _ => null,
      };
    });
    _messenger.setMockStreamHandler(
      _transparency,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          transparency = sink;
        },
        onCancel: (arguments) {
          transparency = null;
        },
      ),
    );
    _messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      viewCalls.add(call);
      if (call.method == 'create') {
        if (createGate case final gate?) await gate.future;
        final arguments = call.arguments as Map<Object?, Object?>;
        final id = arguments['id']! as int;
        final viewType = arguments['viewType']! as String;
        if (viewType != 'cloudy_xui/glass') {
          _createBar(viewType, id, arguments['params'] as Uint8List?);
          return null;
        }
        final name = 'cloudy_xui/glass/$id';
        glassChannels.add(name);
        _messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
          if (call.method == 'setPanes') {
            final panes = call.arguments as Map<Object?, Object?>;
            setPanes.add(panes);
            if (setPanesError case final error?) throw error;
            return setPanesReply?.call(panes);
          }
          return null;
        });
      }
      return null;
    });
    // A test's own tear-downs run before its file's, so the views and the
    // flag's subscription go here, while the fakes still answer them.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await CloudyGlassSupport.debugReset();
      _messenger
        ..setMockMethodCallHandler(_support, null)
        ..setMockStreamHandler(_transparency, null)
        ..setMockMethodCallHandler(SystemChannels.platform_views, null);
      for (final name in glassChannels) {
        _messenger.setMockMethodCallHandler(MethodChannel(name), null);
      }
    });
  }

  /// The id of the last glass view created.
  int get viewId {
    final create = viewCalls.lastWhere(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] ==
              'cloudy_xui/glass',
    );
    return (create.arguments as Map<Object?, Object?>)['id']! as int;
  }

  void _createBar(String viewType, int id, Uint8List? params) {
    final decoded = params == null
        ? null
        : const StandardMessageCodec().decodeMessage(
            ByteData.sublistView(params),
          );
    (barCreated[viewType] ??= []).add(decoded! as Map<Object?, Object?>);
    _barIds[viewType] = id;
    final name = '$viewType/$id';
    glassChannels.add(name);
    _messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
      if (call.method == 'update') {
        (barUpdates[viewType] ??= []).add(
          call.arguments as Map<Object?, Object?>,
        );
        if (updateGate case final gate?) await gate.future;
        if (updateError case final error?) throw error;
      }
      return null;
    });
  }

  /// The bar of [viewType] as Dart last described it: its creation params,
  /// else its latest update.
  Map<Object?, Object?> bar(String viewType) =>
      barUpdates[viewType]?.last ?? barCreated[viewType]!.last;

  /// The native bar of [viewType] sending [method] with [arguments] to Dart;
  /// completes with Dart's reply envelope, which real native never reads.
  Future<ByteData?> barEvent(
    String viewType,
    String method, [
    Object? arguments,
  ]) => _messenger.handlePlatformMessage(
    '$viewType/${_barIds[viewType]}',
    _codec.encodeMethodCall(MethodCall(method, arguments)),
    null,
  );

  /// Native reporting one [phase] of [touch] on pane [id] at host-local
  /// [x], [y].
  Future<void> pointer(
    String phase,
    int id,
    double x,
    double y, {
    int touch = 1,
  }) async {
    await _messenger.handlePlatformMessage(
      'cloudy_xui/glass/$viewId',
      _codec.encodeMethodCall(
        MethodCall('pointer', {
          'phase': phase,
          'id': id,
          'touch': touch,
          'x': x,
          'y': y,
        }),
      ),
      (_) {},
    );
  }
}
