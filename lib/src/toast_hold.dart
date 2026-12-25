// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What keeps the toasts waiting: every surface the package opens over the page
// holds them while it is up. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/toast_edge.dart';
import 'package:flutter/widgets.dart';

/// Hands the parts of the app what they say to the toasts over them.
class CloudyToastScope extends InheritedWidget {
  /// Hands [holds] and [edges] to [child].
  const CloudyToastScope({
    required this.holds,
    required this.edges,
    required super.child,
    super.key,
  });

  /// Who holds the toasts.
  final CloudyToastHolds holds;

  /// What the toasts stand over.
  final CloudyToastEdges edges;

  /// The scope over [context]; null in an app with no stack.
  static CloudyToastScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyToastScope>();

  @override
  bool updateShouldNotify(CloudyToastScope oldWidget) => false;
}

/// Holds the toasts of the `CloudyToastStack` above [context] until the hold's
/// release; null with no stack above. Each surface the package opens takes one
/// while it is up.
///
/// While one is open, not [leaving], the toasts are out of sight, and for as
/// long as one is on the screen at all their time waits and new ones wait with
/// it. A hold whose surface sits in an offstage subtree (an `IndexedStack`
/// child, a `Visibility`) counts nothing while it is hidden: its owner reads
/// `Visibility.of` at the surface, passes it as [onScreen] and reports each
/// change ([CloudyToastHold.onScreen]).
CloudyToastHold? cloudyToastHold(
  BuildContext context, {
  bool Function()? leaving,
  bool onScreen = true,
}) =>
    CloudyToastScope.maybeOf(context)?.holds
        ._take(leaving ?? () => false, onScreen: onScreen);

/// The holds on one stack.
class CloudyToastHolds {
  /// Runs [_onTurn] whenever one comes, goes or changes.
  CloudyToastHolds(this._onTurn);

  final VoidCallback _onTurn;
  final List<CloudyToastHold> _up = [];

  /// Whether the toasts are out of sight: a surface is open.
  bool get hide => _up.any((hold) => hold._onScreen && !hold._leaving());

  /// Whether their time waits: a surface is on the screen, if only on its way
  /// out.
  bool get wait => _up.any((hold) => hold._onScreen);

  CloudyToastHold _take(bool Function() leaving, {required bool onScreen}) {
    final hold = CloudyToastHold._(this, leaving, onScreen);
    _up.add(hold);
    _onTurn();
    return hold;
  }
}

/// One surface's hold on the toasts.
class CloudyToastHold {
  CloudyToastHold._(this._holds, this._leaving, this._onScreen);

  final CloudyToastHolds _holds;
  final bool Function() _leaving;
  bool _onScreen;

  /// The surface may have turned toward or away from leaving.
  void changed() {
    if (_holds._up.contains(this)) _holds._onTurn();
  }

  /// The surface left the screen or came back.
  void onScreen({required bool on}) {
    if (_onScreen == on) return;
    _onScreen = on;
    changed();
  }

  /// Lets the toasts go; once only.
  void release() {
    if (_holds._up.remove(this)) _holds._onTurn();
  }
}
