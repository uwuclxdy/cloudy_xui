// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a part remembers while a lazy list has thrown it away. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/widgets.dart';

/// Keeps one value of a part in the nearest [PageStorage], under the
/// [PageStorageKey]s round it and a [slot] of its own. Without such a key
/// nothing tells one part from the next, so nothing is kept.
@immutable
class CloudyKept<T extends Object> {
  /// The value called [slot].
  const CloudyKept(this.slot);

  /// What tells it from another value of the same part.
  final String slot;

  /// The value at [context]; null when none was kept.
  T? read(BuildContext context) {
    final place = _place(context);
    if (place == null) return null;
    final kept = PageStorage.maybeOf(context)
        ?.readState(context, identifier: place);
    return kept is T ? kept : null;
  }

  /// Keeps [value] at [context].
  void write(BuildContext context, T value) {
    final place = _place(context);
    if (place == null) return;
    PageStorage.maybeOf(context)?.writeState(context, value, identifier: place);
  }

  _Place? _place(BuildContext context) {
    final keys = <Key>[];
    if (context.widget.key case final PageStorageKey<dynamic> key) {
      keys.add(key);
    }
    context.visitAncestorElements((element) {
      if (element.widget is PageStorage) return false;
      if (element.widget.key case final PageStorageKey<dynamic> key) {
        keys.add(key);
      }
      return true;
    });
    return keys.isEmpty ? null : _Place(slot, keys);
  }
}

@immutable
class _Place {
  const _Place(this.slot, this.keys);

  final String slot;
  final List<Key> keys;

  @override
  bool operator ==(Object other) {
    if (other is! _Place || other.slot != slot) return false;
    if (other.keys.length != keys.length) return false;
    for (var i = 0; i < keys.length; i++) {
      if (other.keys[i] != keys[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(slot, Object.hashAll(keys));
}
