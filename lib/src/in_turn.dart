// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A column of so many parts that laying them all out would cost a frame: the
// first screens of it are there at once, the rest joins block by block, one
// with each frame.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Lays [children] out one under another, those past [atOnce] in turn.
/// Internal.
class CloudyInTurn extends StatefulWidget {
  /// Constructs the column.
  const CloudyInTurn({
    required this.children,
    required this.rest,
    required this.atOnce,
    required this.each,
    super.key,
    this.align = CrossAxisAlignment.stretch,
    this.around,
  });

  /// The parts.
  final List<Widget> children;

  /// How high, or about how high, the parts from one on are: their room is
  /// held until they come.
  final double Function(int from) rest;

  /// How many are there in the first frame.
  final int atOnce;

  /// How many join with each frame after it.
  final int each;

  /// How the parts stand beside one another's sides.
  final CrossAxisAlignment align;

  /// Puts something round the parts that are laid out together.
  final Widget Function(Widget parts)? around;

  @override
  State<CloudyInTurn> createState() => _CloudyInTurnState();
}

class _CloudyInTurnState extends State<CloudyInTurn> {
  // The parts in blocks that are each painted by themselves: a scroll, and a
  // block that joins, draws none of the others anew.
  late List<Widget> _blocks = _cut();
  int _there = 1;
  bool _coming = false;

  List<Widget> _cut() {
    final all = widget.children;
    Widget block(int from, int count) {
      final parts = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.align,
        children: all.sublist(from, math.min(all.length, from + count)),
      );
      return RepaintBoundary(child: widget.around?.call(parts) ?? parts);
    }

    return [
      block(0, widget.atOnce),
      for (var i = widget.atOnce; i < all.length; i += widget.each)
        block(i, widget.each),
    ];
  }

  @override
  void initState() {
    super.initState();
    _more();
  }

  @override
  void didUpdateWidget(CloudyInTurn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.children, widget.children) &&
        oldWidget.align == widget.align) {
      return;
    }
    // What was all there and grows by a little is still all there.
    final all = _there == _blocks.length;
    _blocks = _cut();
    _there = math.min(_blocks.length, all ? _there + 1 : _there);
    _more();
  }

  void _more() {
    if (_coming || _there == _blocks.length) return;
    _coming = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _coming = false;
      if (!mounted) return;
      setState(() => _there = math.min(_blocks.length, _there + 1));
      _more();
    });
  }

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: CloudyComes(more: _there < _blocks.length),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: widget.align,
      children: [
        ..._blocks.take(_there),
        if (_there < _blocks.length)
          SizedBox(
            height: widget.rest(widget.atOnce + (_there - 1) * widget.each),
          ),
      ],
    ),
  );
}

/// Told by the box of a [CloudyInTurn] to whoever reads the page: what is in it
/// is there from its beginning on, and maybe not to its end. Internal.
@immutable
class CloudyComes {
  /// Says whether [more] of it is still to come.
  const CloudyComes({required this.more});

  /// Whether the last of it is not there yet.
  final bool more;
}
