// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Whose keyboard it is: a page makes room for its own and stands still for one
// that belongs to a dialog, a sheet or another page over it. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/widgets.dart';

/// Leaves out of the `MediaQuery` of [child], a page, a keyboard that is not
/// the page's.
///
/// While something lies over the page, its keyboard can only go down: one that
/// was up as that came takes the page along as it leaves, and none that comes
/// then is the page's. Once the page is on top again it waits for the keyboard
/// to come down to where it stands, or takes it over in one move when somebody
/// writes on the page.
class CloudyPageKeyboard extends StatefulWidget {
  /// Watches the keyboard for [child].
  const CloudyPageKeyboard({required this.child, super.key});

  /// The page.
  final Widget child;

  @override
  State<CloudyPageKeyboard> createState() => _CloudyPageKeyboardState();
}

class _CloudyPageKeyboardState extends State<CloudyPageKeyboard>
    with SingleTickerProviderStateMixin {
  // How high the keyboard stands, and how high the page has it.
  double? _live;
  double _own = 0;

  // Whether the two may differ: something has lain over the page, and the
  // keyboard has not been where the page has it since.
  bool _apart = false;

  // Whether the page's own last went up: with something over the page it goes
  // on to where it stands.
  bool _comes = false;

  // How far the page has taken it over, from where.
  double _from = 0;
  late final CloudyGlide _taken = CloudyGlide(vsync: this)
    ..addListener(_onTaken);

  // A keyboard that has stood for this long over a page on top is the page's
  // though no field of it had the focus, as with a web view.
  static const Duration _stays = Duration(milliseconds: 500);
  Timer? _wait;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final live = MediaQuery.viewInsetsOf(context).bottom;
    if (_live == null) _own = live;
    _live = live;
    final onTop = CloudyOpener.routesAround(context)
        .every((route) => route.isCurrent);
    if (!onTop) {
      if (_apart) _rest();
      _apart = true;
      _comes = _comes && live >= _own;
      _own = _comes ? live : math.min(_own, live);
    } else if (!_apart) {
      _comes = live > _own;
      _own = live;
    } else if (live <= _own) {
      _meet();
    } else if (_taken.moving) {
      _onTaken();
    } else {
      _await();
    }
  }

  void _meet() {
    _rest();
    _apart = false;
    _own = _live!;
  }

  void _await() {
    _rest();
    if (_writes) return _take();
    _wait = Timer(_stays * timeDilation, _take);
  }

  void _rest() {
    _wait?.cancel();
    _taken.hold(0);
  }

  // Whether a field of this page has the focus.
  bool get _writes {
    final at = FocusManager.instance.primaryFocus?.context;
    if (at?.findAncestorWidgetOfExactType<EditableText>() == null) return false;
    var here = false;
    at!.visitAncestorElements((element) => !(here = element == context));
    return here;
  }

  void _take() {
    _rest();
    _from = _own;
    _taken.go(context, 1);
  }

  void _onTaken() {
    // Put back to its start.
    if (_taken.goal == 0) return;
    setState(() {
      _own = lerpDouble(_from, _live, _taken.value.clamp(0.0, 1.0))!;
      if (!_taken.moving) _meet();
    });
  }

  @override
  void dispose() {
    if (_apart) _rest();
    _taken.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: _own == media.viewInsets.bottom
          ? media
          : media.copyWith(
              viewInsets: media.viewInsets.copyWith(bottom: _own),
              // The safe area under a keyboard that is not there.
              padding: media.padding.copyWith(
                bottom: math.max(
                  media.padding.bottom,
                  media.viewPadding.bottom - _own,
                ),
              ),
            ),
      child: widget.child,
    );
  }
}
