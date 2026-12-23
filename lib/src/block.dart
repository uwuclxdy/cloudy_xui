// The block: a group on one tone, its parts parted by a cut to the ground.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// Things that belong together, on one tone with round corners, parted by a
/// 2px cut to what lies under the block. It wears no line and no shadow: the
/// tone holds it together, and the space round it keeps it apart.
///
/// Each child is a `CloudyPart`, or a widget that builds one: the part paints
/// its share of the block, so a child that is none shows with no ground.
/// Inside another block it is a nested one, its corners smaller and its tone a
/// step off the outer block's; wrap it in [CloudySpace.nested].
///
/// ```dart
/// CloudyBlock(
///   children: [
///     for (final s in running) SessionRow(s), // builds a CloudyPart
///   ],
/// )
/// ```
///
/// A list of things that need no attention stands on the page with no block:
/// the same parts, straight in the list.
class CloudyBlock extends StatelessWidget {
  /// A block of [children], top to bottom.
  const CloudyBlock({required this.children, super.key, this.tone});

  /// What the block says; null is the tone it lies on, plain on the page.
  final CloudyTone? tone;

  /// Its parts.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ground = CloudyGround.maybeOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.cut,
      children: [
        for (final (i, child) in children.indexed)
          CloudySlot(
            // The child's own key, so a part keeps its state when the parts
            // change places.
            key: child.key == null ? null : ValueKey<Key>(child.key!),
            tone: tone ?? ground?.tone ?? CloudyTone.plain,
            nested: ground != null,
            first: i == 0,
            last: i == children.length - 1,
            child: child,
          ),
      ],
    );
  }
}

/// One place in a block: the tone, and which corners are the block's own.
/// Internal: `CloudyPart` reads it.
class CloudySlot extends InheritedTheme {
  /// Puts [child] in a place of a block.
  const CloudySlot({
    required CloudyTone this.tone,
    required this.nested,
    required this.first,
    required this.last,
    required super.child,
    super.key,
  });

  /// No place: what lies inside a part stands in none.
  const CloudySlot.none({required super.child, super.key})
    : tone = null,
      nested = false,
      first = false,
      last = false;

  /// The block's tone; null for no place.
  final CloudyTone? tone;

  /// Whether the block lies inside another.
  final bool nested;

  /// Whether no part stands above it.
  final bool first;

  /// Whether no part stands under it.
  final bool last;

  /// The place at [context]; null outside a block, and inside a part.
  static CloudySlot? maybeOf(BuildContext context) {
    final slot = context.dependOnInheritedWidgetOfExactType<CloudySlot>();
    return slot?.tone == null ? null : slot;
  }

  @override
  Widget wrap(BuildContext context, Widget child) => switch (tone) {
    null => CloudySlot.none(child: child),
    final tone => CloudySlot(
      tone: tone,
      nested: nested,
      first: first,
      last: last,
      child: child,
    ),
  };

  @override
  bool updateShouldNotify(CloudySlot oldWidget) =>
      tone != oldWidget.tone ||
      nested != oldWidget.nested ||
      first != oldWidget.first ||
      last != oldWidget.last;
}
