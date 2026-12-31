// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A lazy list whose rows glide to their places. The machine that moves them is
// glide_sliver.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide_sliver.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// A list whose rows glide to their new places by themselves: a row whose
/// place in [items] changes travels there over the others as a card of its own,
/// while the room it leaves closes and the one it goes to opens; one that is
/// new unfolds, one that is gone folds away. Only the rows in sight are built,
/// however long the list is and however often it changes.
///
/// ```dart
/// CloudyGlideList<Session>(
///   items: sessions, // in the order they stand
///   idOf: (session) => session.id,
///   toneOf: (session) => session.waits ? CloudyTone.needsYou : null,
///   builder: (context, session) => SessionRow(session),
/// )
/// ```
///
/// A row that follows another of the same [toneOf] shares a block with it, cut
/// apart from it as in a `CloudyBlock`; one with no tone stands on the page.
///
/// **What is read stays.** Rows that come, go or change above the first row in
/// sight move nothing on the screen. At its very top the list shows what comes.
///
/// **A finger comes first.** While one is on the list every row stands where
/// it is and no row changes its place; a third of a second after it has gone
/// they go on. A far push is the exception: the row it removes finishes
/// covering and folding even under another finger, and the next push can
/// start in its place. A control of its own inside a row, such as "Allow",
/// stands in the seen family: a `CloudySeenScope` round it, a
/// `CloudySeenTarget` round what the press decides about, and a
/// `CloudySeenGate` round the control. The control never works while a text in
/// that target is cut, so no `CloudyListRow`, whose title is cut to one line,
/// goes in one: it takes the request as its `ask` instead.
///
/// Give [items] a new list, or the same one changed, whenever something
/// changes; each id once. Under reduced motion nothing travels and what is new
/// fades in.
class CloudyGlideList<T> extends StatelessWidget {
  /// A list that scrolls by itself.
  const CloudyGlideList({
    required this.items,
    required this.idOf,
    required this.builder,
    super.key,
    this.toneOf,
    this.same,
    this.controller,
    this.padding = EdgeInsets.zero,
  }) : _sliver = false;

  /// The same list as a sliver, for a `CustomScrollView` that shows more than
  /// this list: a notice over it, a button under it, a second list. It scrolls
  /// down; it does not take a reversed or a sideways scroll view.
  const CloudyGlideList.sliver({
    required this.items,
    required this.idOf,
    required this.builder,
    super.key,
    this.toneOf,
    this.same,
  }) : controller = null,
       padding = EdgeInsets.zero,
       _sliver = true;

  /// What the list shows, top to bottom.
  final List<T> items;

  /// The id of an item: what it is, wherever it stands. No two are equal.
  final Object Function(T item) idOf;

  /// Builds the row of an item: a `CloudyListRow`, a `CloudyBlockRow`, or
  /// anything else that knows its height. Build the same widgets for an item
  /// whatever its state, with other values in them: a row that is wrapped in
  /// something more once it is done starts anew instead of changing.
  final Widget Function(BuildContext context, T item) builder;

  /// The tone of the block an item stands in; null is the page itself. Left
  /// out, every row stands on the page.
  final CloudyTone? Function(T item)? toneOf;

  /// Whether a row may stay as it was built when its item was [same] before.
  /// Left out, every rebuild of the list builds each row in sight again. Pass
  /// `identical` or an equality where the row shows nothing but its item: a
  /// list that changes often then builds only what changed.
  final bool Function(T was, T now)? same;

  /// Reads and moves the scroll.
  final ScrollController? controller;

  /// The space round the rows, as a `CloudyScreen` hands it to its body.
  final EdgeInsets padding;

  final bool _sliver;

  @override
  Widget build(BuildContext context) {
    final list = CloudyGlideSliver<T>(
      items: items,
      idOf: idOf,
      builder: builder,
      toneOf: toneOf,
      same: same,
    );
    if (_sliver) return list;
    return CloudyListEnds(
      child: CustomScrollView(
        controller: controller,
        semanticChildCount: items.length,
        slivers: [SliverPadding(padding: padding, sliver: list)],
      ),
    );
  }
}
