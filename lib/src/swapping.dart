// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwap: a thing that changes in one place, its old and new content
// never printed over each other.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/swap.dart' as shared;
import 'package:flutter/widgets.dart';

/// One thing in a place, changed for another: [builder] for [value]. The old
/// content leaves before the new one comes, so the two are never read over
/// each other, and the box glides from its height to the new content's.
///
/// A rebuild whose [value] equals the last one swaps nothing: the content
/// stays where it is and keeps its state. While the old content goes, it keeps
/// its state and shows its own value, takes no tap, hover, focus or key, and
/// is gone from a screen reader, which meets the new content alone; a focus
/// inside it goes to the scope round the swap. A value that changes back while
/// the old content is still leaving brings that content back, its state kept.
/// Under reduced motion both fade and the height is the new one's at once.
///
/// Use it where two sentences or two small panels take one place, such as a
/// status line or a page body. Not for a list whose rows move, not for a
/// route, and not for text inside a part that fades its own words; a `Hero`
/// tag or a `GlobalKey` is never shared by the content of two values.
///
/// ```dart
/// CloudySwap<String>(
///   value: running ? 'Copying to desktop' : '2965 photos to copy',
///   builder: (context, words) => Text(words, style: CloudyType.row),
/// )
/// ```
class CloudySwap<T> extends StatelessWidget {
  /// Shows [builder] for [value], swapping whenever [value] changes.
  const CloudySwap({required this.value, required this.builder, super.key});

  /// What the content stands for; another value is another thing.
  final T value;

  /// Builds the content of the value that stands there.
  final Widget Function(BuildContext context, T value) builder;

  @override
  Widget build(BuildContext context) => shared.CloudySwap(
    state: value,
    room: shared.CloudySwapRoom.glides,
    inTurn: true,
    alignment: AlignmentDirectional.topStart,
    child: builder(context, value),
  );
}
