// The fake native side of the glass plugin, shared by every test that mounts
// a glass host: the support probe, the Reduce Transparency stream, the
// platform-view creation and each view's pane channel.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _support = MethodChannel('cloudy_xui');
const _transparency = EventChannel('cloudy_xui/reduce_transparency');
const _codec = StandardMethodCodec();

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

  /// Every call the support channel heard.
  final supportCalls = <MethodCall>[];

  /// Every platform-views call (create, dispose, ...).
  final viewCalls = <MethodCall>[];

  /// Every pane list a host sent its native view.
  final setPanes = <Map<Object?, Object?>>[];

  /// The per-view channels created so far.
  final glassChannels = <String>{};

  /// Thrown back at every `setPanes` when set.
  PlatformException? setPanesError;

  /// Holds the probe's reply until completed.
  Completer<void>? supportGate;

  /// Holds each view's creation until completed.
  Completer<void>? createGate;

  /// The live Reduce Transparency stream, once a listener subscribed.
  MockStreamHandlerEventSink? transparency;

  TestDefaultBinaryMessenger get _messenger =>
      tester.binding.defaultBinaryMessenger;

  /// Installs every fake; the test's tear-down removes them.
  void install() {
    _messenger.setMockMethodCallHandler(_support, (call) async {
      supportCalls.add(call);
      if (supportGate case final gate?) await gate.future;
      return call.method == 'glassSupport' ? support : null;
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
        final id = (call.arguments as Map<Object?, Object?>)['id']! as int;
        final name = 'cloudy_xui/glass/$id';
        glassChannels.add(name);
        _messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
          if (call.method == 'setPanes') {
            setPanes.add(call.arguments as Map<Object?, Object?>);
            if (setPanesError case final error?) throw error;
          }
          return null;
        });
      }
      return null;
    });
    addTearDown(() {
      _messenger
        ..setMockMethodCallHandler(_support, null)
        ..setMockStreamHandler(_transparency, null)
        ..setMockMethodCallHandler(SystemChannels.platform_views, null);
      for (final name in glassChannels) {
        _messenger.setMockMethodCallHandler(MethodChannel(name), null);
      }
    });
  }

  /// The id of the last view created.
  int get viewId {
    final create = viewCalls.lastWhere((c) => c.method == 'create');
    return (create.arguments as Map<Object?, Object?>)['id']! as int;
  }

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
