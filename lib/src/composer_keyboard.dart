// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// When a typing box unfolds and when it folds: with the first step of a
// keyboard that comes or goes, and by itself where none does. How it moves is
// its own, see composer_way.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/keyboards.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/widgets.dart';

/// Follows the keyboard for one field. Internal.
class CloudyKeyboardWatch extends ChangeNotifier {
  /// Watches for a field that has the focus or not.
  CloudyKeyboardWatch({required bool focused})
    : _focused = focused,
      _opens = focused {
    _system
      ..watch()
      ..addListener(_told);
  }

  static CloudyKeyboards get _system => CloudyKeyboards.instance;

  /// Whether the box is open for what is written, or on its way there.
  bool get opens => _opens;
  bool _opens;

  bool _focused;

  // A keyboard this much of its height stands, and one that has sunk below it
  // leaves.
  static const double _nearly = 0.87;

  /// How high the keyboard stood last, by the width of the screen. Only Android
  /// tells how high it will be before it comes.
  static final Map<double, double> _heights = {};

  /// Whether the last field to take the focus on this machine brought no
  /// keyboard with it.
  static bool _none = false;

  /// Forgets what other fields have learned about the keyboard.
  @visibleForTesting
  static void debugForget() {
    _heights.clear();
    _none = false;
    _system.debugForget();
  }

  double _now = 0;
  double _width = 0;

  // The highest it has stood since it last came, and how many steps it has gone
  // down since it rested.
  double _peak = 0;
  int _down = 0;

  // A keyboard that has not moved for this long stands; one that has not left
  // after [_stays] has another field; one that is said to be there but takes no
  // room for [_floats] floats over the page.
  static const Duration _still = Duration(milliseconds: 100);
  static const Duration _stays = Duration(milliseconds: 160);
  static const Duration _floats = Duration(milliseconds: 300);

  // Where nobody tells whether a keyboard comes, none does after this long. On
  // Android the first one of an app can take 1.7 s (measured 2026-12-24).
  static Duration get _late => Duration(
    milliseconds: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? 2500
        : 600,
  );

  Timer? _rest;
  Timer? _wait;

  void _after(Duration time, VoidCallback run) {
    _wait?.cancel();
    _wait = Timer(time * timeDilation, run);
  }

  void _turn({required bool open}) {
    if (open == _opens) return;
    _wait?.cancel();
    _opens = open;
    notifyListeners();
  }

  // A machine that is written on with keys of its own: as the system tells,
  // else as far as anybody can guess.
  static bool get _hasKeys =>
      _system.keys ??
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia =>
          _none ||
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional,
        _ => true,
      };

  // Whether the keyboard was there or on its way when the system told last.
  bool _shown = _system.shows;

  // The system told something new, or this field has just taken the focus.
  void _told() {
    final CloudyKeyboards(:keys, :shows, :height) = _system;
    if (shows && height > 0 && _width > 0) _heights[_width] = height;
    final leaves = _shown && !shows;
    _shown = shows;
    if (!_focused) return;
    // Android says that it leaves before it goes a step.
    if (_opens) {
      if (leaves && _now > 0 && keys == false) _turn(open: false);
      return;
    }
    // It will come, however long that takes.
    if (keys == false || shows && height > 0) _wait?.cancel();
    if (_now > 0) {
      if (_up) _turn(open: true);
      return;
    }
    if (_hasKeys || _pushes) {
      _wait?.cancel();
      return _turn(open: true);
    }
    if (shows && height == 0) _after(_floats, () => _turn(open: true));
  }

  // Whether the keyboard stands already.
  bool get _up {
    final tall = _heights[_width];
    return tall != null && _down == 0 && _now >= tall * _nearly;
  }

  // Whether the keyboard is there and has made the window lower instead of
  // lying over it, as in an app that does not draw behind the system's bars.
  bool get _pushes =>
      _system.shows &&
      _system.height > 0 &&
      _whole - _tall >= _system.height * _nearly;

  // How high the window is, and was at the most at this width.
  double _tall = 0;
  double _whole = 0;

  void _measure(Size window) {
    if (window.width != _width) _whole = 0;
    _width = window.width;
    _tall = window.height;
    if (_tall > _whole) _whole = _tall;
  }

  /// Where the keyboard stands as the field joins the page.
  void begin(double now, Size window) {
    if (_width > 0) return;
    _measure(window);
    _now = _peak = now;
  }

  /// The field took the focus or lost it; the box is [open] or not.
  void focus({required bool has, required bool open}) {
    if (has == _focused) return;
    _focused = has;
    _wait?.cancel();
    // One that shows its files or takes a voice does not fold to be written in.
    if (has && open) return _turn(open: true);
    if (!has) {
      // It folds as the keyboard leaves, or at once with none on the screen.
      if (_now == 0) return _turn(open: false);
      return _after(_stays, () => _turn(open: false));
    }
    if (_now == 0 && _hasKeys) return _turn(open: true);
    if (_up) return _turn(open: true);
    // One that is still leaving turns round for the new focus.
    _back = _down > 0;
    if (_now == 0 || _back) _after(_late, _comesNot);
    _told();
  }

  // Whether the field took the focus while the keyboard was on its way down.
  bool _back = false;

  void _comesNot() {
    _none = _now == 0;
    _turn(open: true);
  }

  /// Something was typed: with no keyboard on the screen, on keys.
  void typed() {
    if (!_focused || _opens || _now > 0) return;
    _wait?.cancel();
    _comesNot();
  }

  /// The keyboard stands [now] high over the [window]. Answers whether it has
  /// left a field that still has the focus, as Android's back lets it.
  bool stands(double now, Size window) {
    final tall = _tall;
    _measure(window);
    if (now == _now) {
      if (now == 0 && _tall < tall) _told();
      return false;
    }
    final before = _now;
    _now = now;
    _rest?.cancel();
    if (now > 0) _rest = Timer(_still * timeDilation, _stood);
    if (now > before) {
      _none = false;
      _back = false;
      _down = 0;
      if (now > _peak) _peak = now;
      if (_focused) {
        _wait?.cancel();
        _turn(open: true);
      }
      return false;
    }
    _down++;
    // It makes way for a hardware one, and the writing goes on there.
    if (_system.keys ?? false) return false;
    // One step down is a lower keyboard in its place, and the box stays.
    if (now == 0 || !_focused || _down > 1 && now < _peak * _nearly) {
      _turn(open: false);
    }
    if (now >= _peak / 2) return false;
    _peak = now;
    return _focused && !_back;
  }

  void _stood() {
    _heights[_width] = _now;
    _peak = _now;
    _down = 0;
    // Without the focus it folds when the keyboard has another field.
    if (_focused) _turn(open: true);
  }

  @override
  void dispose() {
    _system.removeListener(_told);
    _rest?.cancel();
    _wait?.cancel();
    super.dispose();
  }
}
