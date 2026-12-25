// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What Android knows of the keyboards before one is on the screen: whether the
// machine is written on with keys of its own, and that one is coming and how
// high it will be. The other side is android/'s Keyboards.kt.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/glass.dart' show cloudyReport;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The keyboards of this machine, as the system tells. It tells its listeners
/// when something changes. Internal.
class CloudyKeyboards extends ChangeNotifier {
  CloudyKeyboards._();

  /// The one of the app.
  static final CloudyKeyboards instance = CloudyKeyboards._();

  static const MethodChannel _channel = MethodChannel('cloudy_xui/keyboard');

  /// Whether a hardware keyboard is written on, so that none comes on the
  /// screen; null where nobody tells.
  bool? get keys => _keys;
  bool? _keys;

  /// Whether the keyboard on the screen is there or on its way.
  bool get shows => _shows;
  bool _shows = false;

  /// How high that one stands in the end, in physical pixels; 0 for one that
  /// floats.
  double get height => _height;
  double _height = 0;

  bool _asked = false;

  /// Asks the system, the first time.
  void watch() {
    if (_asked || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _asked = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') _take(call.arguments);
    });
    unawaited(_ask());
  }

  Future<void> _ask() async {
    try {
      _take(await _channel.invokeMethod<Object?>('watch'));
    } on MissingPluginException {
      // An app that runs without the package's plugin: nobody tells.
    } on Object catch (error, stack) {
      cloudyReport(error, stack, 'while asking Android for its keyboards');
    }
  }

  void _take(Object? told) {
    if (told case {
      'keys': final bool? keys,
      'shows': final bool shows,
      'height': final num height,
    }) {
      if (keys == _keys && shows == _shows && height == _height) return;
      _keys = keys;
      _shows = shows;
      _height = height.toDouble();
      return notifyListeners();
    }
    cloudyReport(
      FormatException('Not what the keyboards are: $told'),
      StackTrace.current,
      'while Android told of its keyboards',
    );
  }

  /// Forgets everything, as in an app that has just started: for tests.
  void debugForget() {
    _asked = false;
    _keys = null;
    _shows = false;
    _height = 0;
    _channel.setMethodCallHandler(null);
  }
}
