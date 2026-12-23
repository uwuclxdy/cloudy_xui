// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Native Liquid Glass behind Flutter chrome on iOS 26+, one opaque tonal
// surface everywhere else. Internal: each chrome surface (tab bar, floating
// panels, sheets, modal) exports its own widget built on these.
//
// A [CloudyGlassHost] is one platform view: a UIGlassContainerEffect holding
// one glass child per [CloudyGlassPane] below it. The host measures each pane
// after the frame and sends the set to native only when it changed. An
// interactive pane's glass takes the touch itself, so Apple's press response
// plays; native reports the touch back and the host re-injects it into
// Flutter's pointer pipeline under [cloudyGlassPointerDevice], so the control
// under the point sees an ordinary press. The glass stays untinted and each
// pane paints the web tint over it in Flutter (the native tintColor rendered
// the light tints blue-violet over dark content); the tint and the content
// ride Apple's press swell together ([CloudyGlassSwell]).
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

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
/// nothing. Internal: the families waiting on the probe, the glass host and
/// the native controls hold with it.
final class CloudyFirstFrameHold {
  /// Defers the first frame now.
  // ignore: unnecessary_type_name_in_constructor
  CloudyFirstFrameHold() {
    WidgetsBinding.instance.deferFirstFrame();
    _timer = Timer(_firstFrameHoldLimit, release);
  }

  Timer? _timer;

  /// Lets the first frame go, if this hold still defers it.
  void release() {
    final timer = _timer;
    if (timer == null) return;
    _timer = null;
    timer.cancel();
    WidgetsBinding.instance.allowFirstFrame();
  }
}

/// The size UIKit draws a native control at; a null width fills the width it
/// is given. Internal.
typedef CloudyControlSize = ({double? width, double height});

/// [raw] as a native control's size report, or null when it is not one.
/// Internal.
CloudyControlSize? cloudyControlSize(Object? raw) => switch (raw) {
  {'width': final double? width, 'height': final double height}
      when _extent(height) && (width == null || _extent(width)) =>
    (width: width, height: height),
  _ => null,
};

bool _extent(double v) => v >= 0 && v.isFinite;

/// The size each kind of native control (`switch`, `slider`, `spinner`,
/// `progress`) takes: measured by native at launch and replaced by each
/// view's own report, so a view of any kind lays out at it from its first
/// frame. Kept with the probe state, so [CloudyGlassSupport.debugReset] drops
/// it. Internal.
Map<String, CloudyControlSize> get cloudyControlSizes =>
    CloudyGlassSupport.instance._controlSizes;

/// The button's metrics as native's probe measured them on the iOS 27.0
/// simulator (iPhone 18 Pro), to the thousandth of a point: for each of
/// Apple's sizes the title font and each shape's extent, its width less the
/// title; under the small size, `plain` holds Apple's plain button, a notice
/// strip's action, measured the same way (2026-11-22, the default text
/// size). An answered probe ([CloudyGlassSupport.debugOverride]) and the
/// tests' fake native seed it. Internal.
const Map<String, Object?> cloudyMeasuredButtonMetrics = {
  'small': {
    'font': 12.0,
    'title': {'width': 20.239, 'height': 25.333},
    'glyphTitle': {'width': 48.239, 'height': 30.0},
    'spinnerTitle': {'width': 46.239, 'height': 28.0},
    'glyph': {'width': 40.0, 'height': 40.0},
    'plain': {
      'font': 12.0,
      'title': {'width': 20.239, 'height': 25.333},
      'glyphTitle': {'width': 48.239, 'height': 30.0},
      'spinnerTitle': {'width': 46.239, 'height': 28.0},
      'glyph': {'width': 40.0, 'height': 30.0},
    },
  },
  'medium': {
    'font': 14.0,
    'title': {'width': 24.168, 'height': 32.0},
    'glyphTitle': {'width': 52.168, 'height': 34.0},
    'spinnerTitle': {'width': 52.502, 'height': 34.333},
    'glyph': {'width': 44.0, 'height': 44.0},
  },
  'large': {
    'font': 16.0,
    'title': {'width': 40.097, 'height': 50.667},
    'glyphTitle': {'width': 68.097, 'height': 50.667},
    'spinnerTitle': {'width': 68.430, 'height': 50.667},
    'glyph': {'width': 60.0, 'height': 60.0},
  },
};

/// The segmented control's metrics as native's probe measured them on the
/// iOS 27.0 simulator (iPhone 18 Pro): the selected title's font, and a
/// segment's extent with its title taken out. An answered probe
/// ([CloudyGlassSupport.debugOverride]) and the tests' fake native seed it.
/// Internal.
const Map<String, Object?> cloudyMeasuredSegmentedMetrics = {
  'font': 13.0,
  'segment': {'width': 18.0, 'height': 32.0},
};

/// The select's metrics as native's probe measured them on the iOS 27.0
/// simulator (iPhone 18 Pro, 2026-10-18, the default text size), to the
/// thousandth of a point: the title's font, and Apple's pop-up button's
/// extent on glass with its title taken out. An answered probe
/// ([CloudyGlassSupport.debugOverride]) and the tests' fake native seed it.
/// Internal.
const Map<String, Object?> cloudyMeasuredSelectMetrics = {
  'font': 14.0,
  'title': {'width': 40.597, 'height': 32.0},
};

/// What native measured at launch, inside the probe's reply, and again after
/// each change of the user's text size, for each kind of control whose size
/// follows its content (`button`, `segmented`, `select`): a tree of named
/// extents in points, which that kind reads to derive each view's size
/// before the view reports its own, on whatever frame the view mounts. Kept
/// with the probe state, so [CloudyGlassSupport.debugReset] drops it.
/// Internal.
Map<String, Object?> get cloudyControlMetrics =>
    CloudyGlassSupport.instance._controlMetrics;

/// Holds the app's first frame until the glass probe answers, while it is
/// still out and no frame went: each family with a native path (the glass
/// host, the bars, `CloudyNativeSwitchover`) calls it as it mounts, so a
/// glass-capable device never shows a frame of the family's own path first,
/// and a first screen holding none is never held. A glass host ([glass])
/// also waits for native's first Reduce Transparency flag when the probe
/// answered before the binding existed. Internal.
void cloudyHoldForProbe({bool glass = false}) =>
    CloudyGlassSupport.instance._holdFirstFrame(glass: glass);

/// Starts the glass probe, unless it already started: `CloudyXuiPlugin`'s
/// registrant entry calls it before `main`. Internal.
void cloudyStartGlassProbe() {
  // A background isolate runs the app's registrant too
  // (BackgroundIsolateBinaryMessenger.ensureInitialized); only the root
  // isolate holds the app's glass state.
  if (ui.RootIsolateToken.instance == null) return;
  CloudyGlassSupport._instance ??= CloudyGlassSupport._(
    // Before main no binding exists; a test calling this has one, which
    // carries its fakes.
    _bindingExists()
        ? CloudyGlassSupport._askChannel
        : CloudyGlassSupport._askEngine,
  );
}

/// Completes once the live glass probe answered or failed, starting it if
/// nothing has: at once off iOS and under [CloudyGlassSupport.debugOverride],
/// so a path picked after it reads the probe's answer. A probe replaced while
/// it waits ([CloudyGlassSupport.debugReset]) is waited out for its
/// successor. Internal.
Future<void> cloudyGlassProbed() async {
  while (true) {
    final support = CloudyGlassSupport.instance;
    await support._answer;
    if (support._current) return;
  }
}

/// Stands in for whether a services binding exists, in a test: the suite
/// always has one, so the probe's leg before `main` is reached only through
/// this. Internal.
@visibleForTesting
bool Function()? debugCloudyGlassBinding;

/// Stands in for the engine's own send, which the probe takes before a
/// binding exists, in a test. Internal.
@visibleForTesting
void Function(
  String name,
  ByteData? data,
  ui.PlatformMessageResponseCallback? callback,
)?
debugCloudyEngineSend;

// Whether a services binding exists to carry the channels. Release keeps no
// record of the binding, so this reads the dispatcher's view-focus hook,
// which two writers set: ServicesBinding as it initializes, and
// flutter_test's dispatcher as it is built, for every widget test. The suite
// therefore never sees ServicesBinding's write; only a device run proves it
// (the hook unset before main, set by the time the probe answers).
bool _bindingExists() =>
    debugCloudyGlassBinding?.call() ??
    ui.PlatformDispatcher.instance.onViewFocusChange != null;

// The button's metrics: each of Apple's three sizes, and only those, holds
// the title font and every shape the button takes.
bool _buttonMetrics(Object? node) =>
    node is Map<Object?, Object?> &&
    node.length == 3 &&
    const ['small', 'medium', 'large'].every((size) => _buttonSize(node[size]));

bool _buttonSize(Object? node) =>
    node is Map<Object?, Object?> &&
    node['font'] is double &&
    const [
      'title',
      'glyphTitle',
      'spinnerTitle',
      'glyph',
    ].every((shape) => cloudyControlSize(node[shape])?.width != null);

// The segmented control's metrics: the title font and a segment's extent.
bool _segmentedMetrics(Object? node) =>
    node is Map<Object?, Object?> &&
    node['font'] is double &&
    cloudyControlSize(node['segment'])?.width != null;

// The select's metrics: the title font and the button's extent less it.
bool _selectMetrics(Object? node) =>
    node is Map<Object?, Object?> &&
    node['font'] is double &&
    cloudyControlSize(node['title'])?.width != null;

// A metrics tree: string keys down to finite, non-negative extents.
bool _metricsTree(Object? node) => switch (node) {
  final double v => _extent(v),
  final Map<Object?, Object?> map =>
    map.isNotEmpty &&
        map.entries.every((e) => e.key is String && _metricsTree(e.value)),
  _ => false,
};

/// [value], a payload native sent, as error text cannot misread it: strings
/// quoted and escaped, maps and lists spelled out. Internal.
String cloudyRepr(Object? value) => switch (value) {
  String() => jsonEncode(value),
  Map<Object?, Object?>() => '{${value.entries.map(_reprEntry).join(', ')}}',
  List<Object?>() => '[${value.map(cloudyRepr).join(', ')}]',
  _ => '$value',
};

String _reprEntry(MapEntry<Object?, Object?> e) =>
    '${cloudyRepr(e.key)}: ${cloudyRepr(e.value)}';

/// Reports [error] as the package's, [context] naming what it was doing.
/// Internal.
void cloudyReport(Object error, StackTrace stack, String context) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'cloudy_xui',
      context: ErrorDescription(context),
    ),
  );
}

/// Runs [callback], which calls the app's own code outside any gesture or
/// frame callback that would report its throw, and reports whatever it
/// throws under [context], as a gesture recognizer reports a throwing
/// `onTap`. Internal.
@pragma('vm:notify-debugger-on-exception')
void cloudyRunAppCallback(String context, VoidCallback callback) {
  try {
    callback();
  } on Object catch (error, stack) {
    cloudyReport(error, stack, context);
  }
}

/// Whether native glass is on: an iOS that ships Liquid Glass (26+) with
/// Reduce Transparency off. Every other platform reads false without a channel
/// call. A Reduce Transparency flip notifies, so every live host swaps between
/// glass and tonal in place.
///
/// An app reads it through [instance]: [value] for whether the package draws
/// glass now, [available] for whether this device can. Both read false until
/// the platform's probe answers, which can land after the first frame; a
/// glass answer and every flip notify, so listen to [instance], or hand it to
/// a `ValueListenableBuilder`, rather than reading it once at launch:
///
/// ```dart
/// ValueListenableBuilder<bool>(
///   valueListenable: CloudyGlassSupport.instance,
///   builder: (context, glass, _) => Text(glass ? 'Glass' : 'Tonal'),
/// )
/// ```
final class CloudyGlassSupport extends ChangeNotifier
    implements ValueListenable<bool> {
  /// Probes the platform through [ask], iOS only: at app launch through
  /// [cloudyStartGlassProbe], else on first use.
  // ignore: unnecessary_type_name_in_constructor
  CloudyGlassSupport._(Future<Object?> Function() ask) {
    if (!_iOS) return;
    _pending = true;
    _answer = _probe(ask).whenComplete(() {
      _pending = false;
      _releaseHold();
    });
  }

  // The answer a test gave in place of the probe: no channel call, no hold.
  // ignore: unnecessary_type_name_in_constructor
  CloudyGlassSupport._answered({
    required bool available,
    required bool reduceTransparency,
  }) {
    _available = available;
    _reduceTransparency = reduceTransparency;
    _controlSizes.addAll(_answeredControlSizes);
    _controlMetrics.addAll(_answeredControlMetrics);
  }

  // No native measures the controls in a test, so an answered probe seeds
  // what native's probe replied on the iOS 27.0 simulator (iPhone 18 Pro); a
  // view's own report still replaces them.
  static const Map<String, CloudyControlSize> _answeredControlSizes = {
    'switch': (width: 63, height: 28),
    'slider': (width: null, height: 34),
    'spinner': (width: 20, height: 20),
    'progress': (width: null, height: 4),
  };

  static const Map<String, Object?> _answeredControlMetrics = {
    'button': cloudyMeasuredButtonMetrics,
    'segmented': cloudyMeasuredSegmentedMetrics,
    'select': cloudyMeasuredSelectMetrics,
  };

  // Whether the probe is still out, and the hold the first family with a
  // native path to mount took on the app's first frame meanwhile
  // ([cloudyHoldForProbe]); a glass host also holds while the flag is
  // pending ([_flagPending]).
  bool _pending = false;
  CloudyFirstFrameHold? _hold;

  // Completes once the probe answered or failed: at once where none runs.
  Future<void> _answer = Future<void>.value();

  void _holdFirstFrame({required bool glass}) {
    if (!(_pending || (glass && _flagPending)) || _hold != null) return;
    if (WidgetsBinding.instance.firstFrameRasterized) return;
    _hold = CloudyFirstFrameHold();
  }

  void _releaseHold() {
    _hold?.release();
    _hold = null;
  }

  static CloudyGlassSupport? _instance;

  /// The process-wide support state, the one an app reads and listens to;
  /// the OS flag it mirrors is global.
  // A process-wide singleton, so a getter and not a constructor.
  // ignore: prefer_constructors_over_static_methods
  static CloudyGlassSupport get instance =>
      _instance ??= CloudyGlassSupport._(_askChannel);

  // Whether this is still the process's state: a probe answering after a
  // test replaced it ([debugOverride], [debugReset]) lands nowhere, but an
  // Error, which goes to the zone that started the probe.
  bool get _current => identical(_instance, this);

  /// Answers [instance] with [available] and [reduceTransparency] in place
  /// of the platform's probe, for a widget test: no channel call, no
  /// first-frame hold and no timer start. As the probe, it answers on iOS
  /// only: under any other platform [available] and [value] read false
  /// whatever it was given. Apple's controls lay out at the sizes Apple gives
  /// them on iOS 27. Call it before the widgets mount, and [debugReset] after
  /// the test:
  ///
  /// ```dart
  /// setUp(() => CloudyGlassSupport.debugOverride(available: false));
  /// tearDown(CloudyGlassSupport.debugReset);
  /// ```
  @visibleForTesting
  static void debugOverride({
    required bool available,
    bool reduceTransparency = false,
  }) {
    final probed = _instance;
    probed?._hold?.release();
    unawaited(probed?._subscription?.cancel());
    _instance = CloudyGlassSupport._answered(
      available: available,
      reduceTransparency: reduceTransparency,
    );
  }

  /// Drops the probed or overridden state, so the next [instance] probes
  /// afresh.
  ///
  /// The flag's stream subscription is cancelled, and native has been sent
  /// its `cancel`, before this returns, so a test can remove the channel's
  /// fake right after it. Call it from a test body, `setUp` or `tearDown`,
  /// awaited or not.
  @visibleForTesting
  static Future<void> debugReset() async {
    _instance?._hold?.release();
    _channel.setMethodCallHandler(null);
    final subscription = _instance?._subscription;
    _instance = null;
    // A broadcast subscription's cancel returns Dart's one shared future,
    // completed in the root zone, never native's reply: awaiting it queues
    // a widget test's body on the root microtask queue, past fake async's
    // last drain, so the next pump's completion waits on a fake microtask
    // nothing flushes.
    unawaited(subscription?.cancel());
  }

  static const MethodChannel _channel = MethodChannel('cloudy_xui');
  static const EventChannel _transparency = EventChannel(
    'cloudy_xui/reduce_transparency',
  );

  static Future<Object?> _askChannel() =>
      _channel.invokeMethod<Object?>('glassSupport');

  // Before main no binding exists to carry the channel, so the call goes to
  // the engine itself and the reply is decoded as the channel would.
  static Future<Object?> _askEngine() async {
    final codec = _channel.codec;
    final answered = Completer<ByteData?>();
    (debugCloudyEngineSend ??
        ui.PlatformDispatcher.instance.sendPlatformMessage)(
      _channel.name,
      codec.encodeMethodCall(const MethodCall('glassSupport')),
      answered.complete,
    );
    final reply = await answered.future;
    if (reply == null) {
      throw MissingPluginException(
        'No implementation found for method glassSupport on channel '
        '${_channel.name}',
      );
    }
    return codec.decodeEnvelope(reply);
  }

  static bool get _iOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool _available = false;
  bool _reduceTransparency = false;
  final Map<String, CloudyControlSize> _controlSizes = {};
  final Map<String, Object?> _controlMetrics = {};
  // Held for the process, the OS flag outliving every host; debugReset
  // cancels it.
  // ignore: cancel_subscriptions
  StreamSubscription<Object?>? _subscription;

  /// Whether the package draws glass now: [available], with Reduce
  /// Transparency read as off.
  @override
  bool get value => available && !_reduceTransparency && !_flagPending;

  /// Whether the OS ships Liquid Glass (iOS 26+), whatever Reduce
  /// Transparency says: Apple's own bars stay native and handle it themselves.
  bool get available => _available && _iOS;

  static const String _probeFailed =
      'while probing native glass support; the glass surfaces stay tonal';

  Future<void> _probe(Future<Object?> Function() ask) async {
    final Object? reply;
    // An Error too: every alert awaits this probe, so a throw left in it
    // would fail each one for the process's life.
    try {
      reply = await ask();
    } on Exception catch (error, stack) {
      if (!_current) return;
      cloudyReport(error, stack, _probeFailed);
      return;
    } on Object catch (error, stack) {
      _probeErred(error, stack);
      return;
    }
    if (!_current) return;
    switch (reply) {
      case {
        'available': final bool available,
        'reduceTransparency': final bool reduce,
      }:
        _available = available;
        _reduceTransparency = reduce;
        if (reply case {'controls': final Object? controls}) {
          _seedControlSizes(controls);
        }
        if (available) {
          _seedControlMetrics(reply['metrics'], 'glassSupport sent metrics');
        }
      default:
        cloudyReport(
          FormatException(
            'glassSupport replied ${reply.runtimeType}: ${cloudyRepr(reply)}',
          ),
          StackTrace.current,
          'while reading the native glass support reply; the glass surfaces '
          'stay tonal',
        );
        return;
    }
    if (!_available) return;
    _unwired = true;
    _flagPending = !_bindingExists();
    notifyListeners();
    _wire();
  }

  // A probe's Error, a bug, rethrown inside a catch the pragma marks, so a
  // debugger stops on it as uncaught (the pragma reaches only the function
  // holding the catch, and the routine Exception arm stays unmarked). A
  // replaced probe's goes to the zone that started it: the process-wide
  // report would fail whichever test runs when the reply lands.
  @pragma('vm:notify-debugger-on-exception')
  void _probeErred(Object error, StackTrace stack) {
    try {
      Error.throwWithStackTrace(error, stack);
    } on Object catch (error, stack) {
      if (_current) {
        cloudyReport(error, stack, _probeFailed);
      } else {
        Zone.current.handleUncaughtError(error, stack);
      }
    }
  }

  // Set once the probe answered with glass, until [_wire] ran: native's
  // unasked metrics and the Reduce Transparency flag need the binding. A
  // probe sent before main can answer ahead of it; they then wait for the
  // first listener added once a binding exists, a widget, and
  // [_flagPending] covers the flag meanwhile.
  bool _unwired = false;

  // Set when the probe answered before the binding existed, until native's
  // first Reduce Transparency event: the user may have turned it on since
  // the answer, so [value] reads tonal and a glass host mounting before the
  // first frame holds it ([cloudyHoldForProbe]) until that event.
  bool _flagPending = false;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _wire();
  }

  void _wire() {
    if (!_unwired || !_bindingExists()) return;
    _unwired = false;
    _channel.setMethodCallHandler(_onNative);
    _subscription = _transparency.receiveBroadcastStream().listen(
      (flag) {
        if (flag is! bool) {
          _flagFailed(
            FormatException('reduce_transparency sent ${cloudyRepr(flag)}'),
            StackTrace.current,
            'while reading a Reduce Transparency change',
          );
          return;
        }
        final pending = _flagPending;
        if (flag == _reduceTransparency && !pending) return;
        _reduceTransparency = flag;
        _settleFlag(pending);
      },
      onError: (Object error, StackTrace stack) =>
          _flagFailed(error, stack, 'while listening for Reduce Transparency'),
    );
  }

  // A failed or malformed flag. While it is pending none was ever delivered,
  // so the glass surfaces settle tonal, as the probe's own error path keeps
  // them, and a held first frame goes; after it, the last flag stays.
  void _flagFailed(Object error, StackTrace stack, String reading) {
    final pending = _flagPending;
    cloudyReport(
      error,
      stack,
      '$reading; '
      '${pending ? 'the glass surfaces stay tonal' : 'the last flag stays'}',
    );
    if (!pending) return;
    _reduceTransparency = true;
    _settleFlag(true);
  }

  // The flag is known: hosts rebuild on it, and a hold that waited for it
  // lets the first frame go after they did.
  void _settleFlag(bool pending) {
    _flagPending = false;
    notifyListeners();
    if (pending) _releaseHold();
  }

  // Native measures each kind of control once at launch, so the first view
  // of a kind, mounted on any later frame, lays out at Apple's size.
  void _seedControlSizes(Object? raw) {
    final sizes = <String, CloudyControlSize>{
      if (raw is Map<Object?, Object?>)
        for (final MapEntry(:key, :value) in raw.entries)
          if ((key, cloudyControlSize(value)) case (
            final String kind,
            final size?,
          ))
            kind: size,
    };
    if (raw is! Map<Object?, Object?> || sizes.length != raw.length) {
      cloudyReport(
        FormatException('glassSupport sent controls ${cloudyRepr(raw)}'),
        StackTrace.current,
        "while reading the native controls' sizes; each control lays out at "
        'its own report',
      );
      return;
    }
    _controlSizes.addAll(sizes);
  }

  // Native measures the button, the segmented control and the select inside
  // the probe, so one mounting on any later frame lays out at its own
  // content's size; native's iOS 26+ reply always carries them, and native
  // sends them again when the user's text size changes. Each kind stands on
  // its own: one kind's malformed metrics leave the others'.
  void _seedControlMetrics(Object? raw, String sent) {
    if (raw is! Map<Object?, Object?>) {
      cloudyReport(
        FormatException('$sent ${cloudyRepr(raw)}'),
        StackTrace.current,
        "while reading the native controls' metrics; "
        '${_fallback(_metricsKinds.keys)}',
      );
      return;
    }
    for (final MapEntry(key: kind, value: (:name, :valid))
        in _metricsKinds.entries) {
      final node = raw[kind];
      if (_metricsTree(node) && valid(node)) {
        _controlMetrics[kind] = node;
        continue;
      }
      cloudyReport(
        FormatException('$sent $kind ${cloudyRepr(node)}'),
        StackTrace.current,
        "while reading the native $name's metrics; ${_fallback([kind])}",
      );
    }
  }

  // What a kind falls back to after malformed metrics: those native sent
  // before, else each control's own report.
  String _fallback(Iterable<String> kinds) {
    final names = <String, List<String>>{};
    for (final kind in kinds) {
      final fallback = _controlMetrics.containsKey(kind)
          ? 'keeps the metrics native sent before'
          : 'lays out at its own report';
      (names[fallback] ??= []).add(_metricsKinds[kind]!.name);
    }
    return [
      for (final MapEntry(key: fallback, value: kinds) in names.entries)
        'each ${kinds.join(' and ')} $fallback',
    ].join('; ');
  }

  static const Map<String, ({String name, bool Function(Object?) valid})>
  _metricsKinds = {
    'button': (name: 'button', valid: _buttonMetrics),
    'segmented': (name: 'segmented control', valid: _segmentedMetrics),
    'select': (name: 'select', valid: _selectMetrics),
  };

  // What native sends unasked: the metrics again after a text size change,
  // so a control mounting or changing after it lays out at the new size, and
  // a checkbox row toggled in Apple's menu, which stays up.
  Future<Object?> _onNative(MethodCall call) async {
    switch (call.method) {
      case 'metrics':
        _seedControlMetrics(call.arguments, 'metrics sent');
      case 'menuToggled':
        cloudyMenuToggled?.call(call.arguments);
      default:
        throw MissingPluginException('no glass support method ${call.method}');
    }
    return null;
  }
}

/// Where native's `menuToggled {id, index, version, checked}` goes: a
/// checkbox row of Apple's menu that native flipped and drew. The menu family
/// sets it once a menu presents, as no menu shows before. Internal.
void Function(Object? arguments)? cloudyMenuToggled;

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

  /// Corners concentric with the container's; the tonal surface takes
  /// [fallback], as the tint does until native resolves the corners.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.concentric({required double fallback})
    : _kind = _ShapeKind.concentric,
      radius = fallback,
      topLeft = null,
      topRight = null,
      bottomLeft = null,
      bottomRight = null;

  /// One shape per corner: a sheet's fixed top beside its concentric bottom.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyGlassShape.corners({
    required CloudyGlassCorner this.topLeft,
    required CloudyGlassCorner this.topRight,
    required CloudyGlassCorner this.bottomLeft,
    required CloudyGlassCorner this.bottomRight,
  }) : _kind = _ShapeKind.corners,
       radius = 0;

  final _ShapeKind _kind;

  /// The fixed radius, or the concentric shape's fallback; 0 for a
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

  /// The corner radius a [size] pane paints with off glass.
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

/// The palette a glass surface's subtree reads (the web glass block): the
/// text2 and dim text steps, danger, disabled, the first two chart series, the
/// accent text and the accent re-floored, the quiet fill and the accent line
/// mixed opaque from the re-floored accent onto the surface's own [ground],
/// the glass icon dim, and [ground] as the tint ground and the glass ground.
CloudyPalette cloudyGlassPalette(CloudyPalette p, Color ground) {
  final glass = p.copyWith(accent: p.glassAccent);
  return glass.copyWith(
    text2: p.glassText2,
    text3: p.glassDim,
    text4: p.glassDim,
    textPlaceholder: p.glassDim,
    textDisabled: p.glassDisabled,
    danger: p.glassDanger,
    dangerText: p.glassDangerText,
    chartSeries: [...p.glassSeries, ...p.chartSeries.skip(2)],
    accentText: p.glassAccentText,
    accentQuiet: CloudyMix.glassQuiet(glass, ground),
    accentLine: CloudyMix.glassLine(glass, ground),
    iconDim: CloudyIconDim.glass,
    tintGround: ground,
    glassGround: ground,
  );
}

/// Whether [context] paints inside a [CloudyGlassHost]'s surface: a host
/// above it in the element tree holds it, unless an [OverlayPortal] between
/// the two lifts it into an [Overlay] that sits above that host (a panel
/// opened from a glass bar inherits the bar's scope but paints beside it).
///
/// The walk ends at the first host on the paint path, or at the first point
/// with no host above it, so a context with no host above walks nothing. A
/// lift into the root Overlay walks on to the root while a host still lies
/// above the Overlays it passes: only the whole chain names the outermost.
bool cloudyGlassNested(BuildContext context) {
  debugCloudyGlassNestedVisited = 0;
  bool hostAbove(BuildContext e) =>
      e.getElementForInheritedWidgetOfExactType<_GlassHostScope>() != null;
  if (!hostAbove(context)) return false;
  // Set while an OverlayPortal lift is in flight: true when its target is
  // the root Overlay, the outermost one, false for the nearest.
  bool? liftToRoot;
  // Whether a root lift has passed an Overlay. Each one it passed had a host
  // above it, so once the chain ends a host lies above the outermost, the
  // lift's target, and nothing above that Overlay can lift again.
  var passedOverlay = false;
  bool? nested;
  var visited = 0;
  // The two elements below the one visited.
  var below = context as Element;
  Element? twoBelow;
  context.visitAncestorElements((element) {
    visited++;
    final widget = element.widget;
    if (liftToRoot != null) {
      if (widget is Overlay) {
        // Every Overlay the lift can still target sits at or above this one,
        // so with no host above it the lift lands beside every host.
        if (!hostAbove(element)) {
          nested = false;
        } else if (liftToRoot!) {
          passedOverlay = true;
        } else {
          liftToRoot = null;
        }
      }
    } else if (widget is _GlassHostScope) {
      nested = true;
    } else if (widget is OverlayPortal && twoBelow?.slot != null) {
      // The portal's render widget holds two children: the regular one with
      // no slot, the overlay child slotted at its overlay location. Coming up
      // from the overlay child, every host short of the target Overlay is
      // painted beside, not around.
      liftToRoot = widget.overlayLocation == OverlayChildLocation.rootOverlay;
      passedOverlay = false;
    }
    twoBelow = below;
    below = element;
    return nested == null;
  });
  debugCloudyGlassNestedVisited = visited;
  return nested ?? (liftToRoot == true && passedOverlay);
}

/// The ancestor elements the last [cloudyGlassNested] call visited, in a
/// test. Internal.
@visibleForTesting
int debugCloudyGlassNestedVisited = 0;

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
  _ActivePointer(this.pointer, this.position, this.viewId);

  final int pointer;
  Offset position;
  // The view the pointer went down in, kept so a cancel needs no attached
  // host to address it.
  final int viewId;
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

  // The instance this host listens to, held so dispose never creates one.
  late final CloudyGlassSupport _support;

  // Whether the last nesting check found this host inside another one.
  bool _nested = false;

  bool get _glass => !widget.tonal && !_nested && _support.value;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    if (!widget.tonal) cloudyHoldForProbe(glass: true);
    _holdForView();
  }

  // Holds the first frame until this host's native view exists, so the first
  // frame on glass never shows its panes bare.
  CloudyFirstFrameHold? _viewHold;

  void _holdForView() {
    if (!_glass || _channel != null || _viewHold != null) return;
    if (WidgetsBinding.instance.firstFrameRasterized) return;
    _viewHold = CloudyFirstFrameHold();
  }

  void _releaseViewHold() {
    _viewHold?.release();
    _viewHold = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkNesting();
  }

  // A move under a host reaches only activate: didChangeDependencies reruns
  // there only for a state holding inherited dependencies.
  @override
  void activate() {
    super.activate();
    _checkNesting();
  }

  // Answers for the host's place now; each event that can move this host
  // under another, or turn it glass where it stands, calls it. A nested host
  // reports once per nesting and paints tonal until it leaves.
  void _checkNesting() {
    final nested = !widget.tonal && cloudyGlassNested(context);
    if (nested == _nested) return;
    _nested = nested;
    if (nested) _scheduleNestedReport();
    _onGlassChanged();
  }

  // Reported after the frame: an app's FlutterError.onError that throws
  // mid-activate or mid-didChangeDependencies would leave the element tree
  // half-built, where a post-frame throw costs nothing but the report.
  void _scheduleNestedReport() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // A host that left the nesting within the frame has nothing to report.
      if (!mounted || !_nested) return;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            'CloudyGlassHost inside another CloudyGlassHost.\n'
            'Glass never nests: place the inner surface beside the outer '
            'host, or make it a pane of it.',
          ),
          library: 'cloudy_xui',
          context: ErrorDescription('while placing a CloudyGlassHost'),
        ),
      );
    }, debugLabel: 'CloudyGlassHost.reportNested');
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
      _releaseViewHold();
      _closeChannel();
    }
  }

  /// Ends every re-injected pointer still down, so a control pressed when
  /// its view goes away lets go instead of staying pressed. Every caller can
  /// run inside a lifecycle hook, so each cancel goes after the frame.
  void _releasePointers() {
    for (final touch in [..._pointers.keys]) {
      _cancel(touch, later: true);
    }
  }

  void _closeChannel() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _sent = null;
    _sentSpacing = null;
    _resolved.clear();
    _releasePointers();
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
            (Object error, StackTrace stack) => cloudyReport(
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
    if (phase == 'cancel') {
      _cancel(touch);
      return;
    }
    final host = context.findRenderObject();
    if (!mounted || host is! RenderBox || !host.attached) return;
    final global = host.localToGlobal(local);
    final viewId = View.of(context).viewId;
    final active = _pointers[touch];
    final PointerEvent event;
    switch (phase) {
      case 'down':
        if (active != null) return;
        final pointer = _GlassInput.nextPointer();
        _pointers[touch] = _ActivePointer(pointer, global, viewId);
        event = PointerDownEvent(
          viewId: viewId,
          pointer: pointer,
          device: cloudyGlassPointerDevice,
          position: global,
        );
      case 'move':
        if (active == null) return;
        event = PointerMoveEvent(
          viewId: viewId,
          pointer: active.pointer,
          device: cloudyGlassPointerDevice,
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
          position: global,
        );
      default:
        throw ArgumentError.value(phase, 'phase', 'not a glass pointer phase');
    }
    _dispatch(event);
  }

  // Ends [touch] from what its down recorded: a host that is detaching, being
  // moved or disposed still lets the gesture arena close the pointer. [later]
  // sends it after the frame: from a lifecycle hook the cancel would run
  // inside the build or the finalize lock, where an ancestor that sets state
  // on it trips the framework.
  void _cancel(int touch, {bool later = false}) {
    final active = _pointers.remove(touch);
    if (active == null) return;
    final event = PointerCancelEvent(
      viewId: active.viewId,
      pointer: active.pointer,
      device: cloudyGlassPointerDevice,
      position: active.position,
    );
    if (!later) {
      _dispatch(event);
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _dispatch(event),
      debugLabel: 'CloudyGlassHost.cancel',
    );
  }

  static void _dispatch(PointerEvent event) {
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
    if (oldWidget.tonal != widget.tonal) {
      _checkNesting();
      _onGlassChanged();
    }
    if (oldWidget.spacing != widget.spacing) scheduleMeasure();
  }

  Widget _platformView() {
    return UiKitView(
      viewType: _viewType,
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      // With this policy the glass sees the whole touch, so its press response
      // plays while Flutter still owns the hit test.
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
    final tint = widget.material.tint(p);
    return _GlassPaneGate(
      blocking: glass && widget.interactive,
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

/// While [blocking] (glass on, an interactive pane), refuses every real
/// pointer, so the platform view below takes it and native glass gets the
/// touch (a Flutter hit above the view blocks native from the touch), and
/// admits the host's re-injected ones. Reports each paint to the host,
/// which re-measures the panes after the frame.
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
