// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';

/// A batch of sessions kept in list order until the toast goes away.
class Archive<T> {
  /// Rebuilds the list on a push or undo. Only [remove] releases the sessions.
  new(this.changed, this.remove);

  /// The list changed.
  final VoidCallback changed;

  /// Takes the archived sessions out of the store for good.
  final ValueChanged<Set<T>> remove;

  final _hidden = <T>{};
  VoidCallback? _dismiss;

  /// The row action, only for sessions no longer at work.
  static CloudySwipeAction action(VoidCallback run) => CloudySwipeAction(
    icon: CloudyIcons.folder,
    label: 'Archive', // PLACEHOLDER(copy)
    farPush: true,
    onPressed: run,
  );

  /// Whether the list still shows [item].
  bool shows(T item) => !_hidden.contains(item);

  /// Hides [item] with the others under one offer to undo.
  void hide(BuildContext context, T item) {
    if (!_hidden.add(item)) return;
    changed();
    // All previous onLeave callbacks run too. Only the latest offer owns the
    // batch, including when an old toast is still on its way off the screen.
    late final VoidCallback dismiss;
    _dismiss = dismiss = CloudyToast.show(
      context,
      id: this,
      title: '${_hidden.length} archived', // PLACEHOLDER(copy)
      action: CloudyToastAction(
        label: 'Undo', // PLACEHOLDER(copy)
        onPressed: () {
          if (_dismiss != dismiss) return;
          _dismiss = null;
          _hidden.clear();
          changed();
        },
      ),
      onLeave: () {
        if (_dismiss != dismiss) return;
        _dismiss = null;
        remove(_hidden);
        _hidden.clear();
      },
    );
  }

  /// The store owns all remaining sessions when it closes.
  void dispose() {
    final dismiss = _dismiss;
    _dismiss = null;
    dismiss?.call();
  }
}
