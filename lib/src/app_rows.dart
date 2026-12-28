// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The two presses of pressable.dart as an app writes them. The package exports
// these, and its own parts build on those: so a panel tells a row its app put
// there from one that a part of the package builds inside itself, and neither
// has to say so.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/panel_rows.dart' show CloudyListed;
import 'package:cloudy_xui/src/pressable.dart' as ours;

const CloudyListed _byApp = (what: null, noted: null, leads: false);

/// Anything a finger can press that has no part of its own: a picture, an icon
/// in a page's head. A button is a `CloudyButton`, a row of a block or a list a
/// [CloudyBlockRow], and a row of a menu a `CloudyMenuItem` in the [menu] of
/// the part that opens it.
///
/// A press runs [onPressed] or opens the [menu], whichever it is given.
///
/// Its ground answers in the frame the finger lands: it goes over into
/// [pressedFill], and one that is there at rest draws in by up to
/// `CloudyMotion.sink` a side and rounds to [pressedCorners]. [child] stands
/// still. A finger that slides off lets it go and fires nothing. A mouse gets
/// the same ground, fainter. Enter and Space fire it once per press, focus
/// wears the package's ring, and a finger reaches 48 by 48 on Android and 44
/// by 44 on iOS however small [child] is.
///
/// ```dart
/// CloudyPressable(
///   onPressed: () => Navigator.pop(context),
///   semanticLabel: 'Back',
///   groundInset: const EdgeInsets.all(CloudySpace.loose),
///   child: const SizedBox.square(
///     dimension: CloudyControls.hit,
///     child: Center(child: CloudyIcon(CloudyIcons.arrowLeft)),
///   ),
/// )
/// ```
///
/// Without a [fill] and as wide as the `CloudyPanelRoute` it lies in, it is a
/// row of that panel: see there.
class CloudyPressable extends ours.CloudyPressable {
  /// Makes [child] pressable.
  const CloudyPressable({
    required super.semanticLabel,
    required super.child,
    super.key,
    super.onPressed,
    super.menu,
    super.id,
    super.fill,
    super.pressedFill,
    super.corners,
    super.pressedCorners,
    super.semanticValue,
    super.busy,
    super.link,
    super.toggled,
    super.checked,
    super.mixed,
    super.selected,
    super.expanded,
    super.inMutuallyExclusiveGroup,
    super.button,
    super.role,
    super.cursor,
    super.touchBand,
    super.groundInset,
    super.childCovers,
    super.focusNode,
    super.autofocus,
  }) : super(listed: _byApp);
}

/// One row: of a `CloudyBlock`, or straight on the page.
///
/// In a block it takes the block's tone and its place's corners; on the page
/// it has no ground of its own until a finger is on it. Either way its text
/// starts `CloudySpace.text` from the screen's edge when the list is inset by
/// `CloudySpace.edge`, so rows in and outside a block share one edge. When its
/// tone or its place in the block changes, its ground goes over into the new
/// one.
///
/// A row that does something is a [CloudyBlockRow.pressable]: a press runs its
/// [onPressed] or opens its [menu]. This one only shows, or holds a control of
/// its own. Never nest a pressable row in one: a row does one thing, or its
/// control does.
///
/// Straight in a `CloudyPanelRoute` it is a row of that panel: see there.
class CloudyBlockRow extends ours.CloudyBlockRow {
  /// A row that is not pressed.
  const CloudyBlockRow({
    required super.child,
    super.key,
    super.tone,
    super.minHeight,
    super.padding,
  }) : super(listed: _byApp);

  /// A row a finger presses: [CloudyPressable]'s press, in the row's shape.
  const CloudyBlockRow.pressable({
    required super.semanticLabel,
    required super.child,
    super.key,
    super.onPressed,
    super.menu,
    super.tone,
    super.minHeight,
    super.padding,
    super.id,
    super.semanticValue,
    super.busy,
    super.link,
    super.toggled,
    super.checked,
    super.mixed,
    super.selected,
    super.expanded,
    super.inMutuallyExclusiveGroup,
    super.button,
    super.role,
    super.cursor,
    super.groundInset,
    super.drawsIn,
    super.focusNode,
    super.autofocus,
  }) : super.pressable(listed: _byApp);
}
