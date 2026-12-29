// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyNotices: all the notices a page or a section is under, in one block.
// One stands as it is. Of several only the worst shows, with how many more
// there are; a tap brings the others out from under it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/page_room.dart' show CloudyPageRoom;
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/whole.dart' show CloudyOneThing;
import 'package:cloudy_xui/src/with_buttons.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What is wrong with a page or a section, for as long as it is so.
///
/// Lay it where the notices belong and hand it the ones there are now, none
/// included: a new one unfolds, one that is gone folds away.
///
/// ```dart
/// CloudyNotices(
///   margin: const EdgeInsets.only(bottom: CloudySpace.between),
///   notices: [
///     if (offline)
///       const CloudyCallout(
///         key: ValueKey('offline'),
///         variant: CloudyCalloutVariant.warning,
///         title: 'No connection',
///         body: 'What you see is from this morning.',
///       ),
///     if (refused != null)
///       CloudyCallout(
///         key: const ValueKey('refused'),
///         variant: CloudyCalloutVariant.danger,
///         title: 'The computer refused the message',
///         body: refused,
///         actions: [CloudyButton(label: 'Try again', onPressed: send)],
///       ),
///   ],
/// )
/// ```
///
/// Two or more show the worst alone and a number; a tap shows them all, and
/// from then on each opens to its reason by itself. The one that leads is read
/// out as it comes or takes the lead, if a `CloudyCallout` of its variant is;
/// the others wait to be opened. With [shut] a single one too is only its
/// title, which opens to the rest: the form where there is little room, over a
/// typing box.
///
/// Of each callout it reads the title, the body, the variant, the icon, the
/// actions, the detail and its [CloudyCallout.pageNotice]; how it comes and
/// goes is this block's. A callout with no title shows its body as the line,
/// and its actions with it: there is nothing more to open. Give each a key: by
/// it the block knows one that changed its words from a new one; without one
/// its title stands in.
class CloudyNotices extends StatefulWidget implements CloudyOwnBlock {
  /// Constructs the block.
  const CloudyNotices({
    required this.notices,
    super.key,
    this.shut = false,
    this.margin = EdgeInsets.zero,
  });

  /// The notices there are now, in any order: the worst leads.
  final List<CloudyCallout> notices;

  /// Whether each shows its title alone until it is opened.
  final bool shut;

  /// The room round the block, which comes and goes with it.
  final EdgeInsets margin;

  @override
  State<CloudyNotices> createState() => _CloudyNoticesState();
}

/// One notice on its way in, standing or on its way out.
class _Entry {
  _Entry(this.notice, {this.arrives = false}) : id = idOf(notice);

  // The variant is a part of it: a notice that turns worse changes its place,
  // so it leaves there and arrives here.
  static Object idOf(CloudyCallout notice) =>
      (notice.key ?? notice.title ?? notice.body, notice.variant);

  final Object id;

  /// Whether it unfolds; the ones the block begins with stand there.
  final bool arrives;
  CloudyCallout notice;

  /// Whether the app no longer hands it in.
  bool gone = false;

  /// Whether nothing of it is in sight.
  bool away = true;

  /// Whether its reason was opened by hand.
  bool open = false;

  /// Whether the person has pressed it since it leads: it is no news then.
  bool heard = false;

  int get weight => switch (notice.variant) {
    CloudyCalloutVariant.danger => 0,
    CloudyCalloutVariant.warning => 1,
    CloudyCalloutVariant.neutral => 2,
    CloudyCalloutVariant.success => 3,
  };
}

class _CloudyNoticesState extends State<CloudyNotices> {
  // The worst first; ones on their way out keep their place.
  final List<_Entry> _entries = [];

  /// Whether every notice shows, or the worst alone.
  bool _all = false;

  /// The worst of those there are; with the last one gone it stays that one,
  /// and folds away as it stands.
  _Entry? _lead;

  /// How many there are, or were before the last ones went.
  int _count = 0;

  Iterable<_Entry> get _standing => _entries.where((entry) => !entry.gone);

  @override
  void initState() {
    super.initState();
    _take(arrive: false);
  }

  @override
  void didUpdateWidget(CloudyNotices oldWidget) {
    super.didUpdateWidget(oldWidget);
    _take(arrive: true);
  }

  /// Whether what opens or shuts now does so as one block, top to bottom, and
  /// not each notice by itself.
  bool _inTurn = false;

  void _take({required bool arrive}) {
    _inTurn = false;
    final now = {for (final n in widget.notices) _Entry.idOf(n): n};
    // One that goes while it is out of sight has no way out to play.
    _entries.removeWhere((e) => e.away && !now.containsKey(e.id));
    for (final entry in _entries) {
      final notice = now.remove(entry.id);
      entry.gone = notice == null;
      if (notice != null) entry.notice = notice;
    }
    for (final notice in now.values) {
      final entry = _Entry(notice, arrives: arrive);
      final at = _entries.indexWhere((other) => other.weight > entry.weight);
      _entries.insert(at < 0 ? _entries.length : at, entry);
    }
    final standing = _standing.length;
    if (standing > 0) _count = standing;
    if (standing == 1) _all = false;
    final lead = _standing.firstOrNull ?? _lead;
    if (lead != _lead) lead?.heard = false;
    _lead = lead;
    for (final entry in _standing) {
      if (_shows(entry)) entry.away = false;
    }
  }

  bool _shows(_Entry entry) => !entry.gone && (entry == _lead || _all);

  void _press(_Entry entry, {required bool leads}) => setState(() {
    entry.heard = entry == _lead;
    if (!leads) {
      entry.open = !entry.open;
      return;
    }
    _all = !_all;
    _inTurn = true;
    for (final other in _entries) {
      other.open = false;
      if (_shows(other)) other.away = false;
    }
  });

  void _leave(_Entry entry) {
    entry.away = true;
    if (entry.gone) setState(() => _entries.remove(entry));
  }

  @override
  Widget build(BuildContext context) {
    final nested =
        CloudyCardGround.of(context) || CloudyGround.maybeOf(context) != null;
    final palette = CloudyTokens.of(context).palette;
    final several = _count > 1;
    final there = _standing.isNotEmpty;
    final last = _all ? _standing.lastOrNull : _lead;
    var above = false;
    final rows = <Widget>[];
    // The reason of the one that leads opens first, and then the others.
    final reasons = widget.shut && _lead != null && _opens(_lead!.notice)
        ? 1
        : 0;
    var turn = reasons;
    (double, double)? part(int i) => _inTurn && several
        ? (i / (_count - 1 + reasons), (i + 1) / (_count - 1 + reasons))
        : null;
    for (final entry in _entries) {
      final leads = entry == _lead;
      final shown = _shows(entry);
      final its = leads || entry.gone ? null : part(turn++);
      rows
        // The cut over it is there while something stands over it.
        ..add(
          CloudyFold.inTurn(
            key: ValueKey(('cut', entry.id)),
            part: its,
            open: above && shown,
            child: const SizedBox(height: CloudySpace.cut),
          ),
        )
        ..add(
          CloudyFold.inTurn(
            key: ValueKey(entry.id),
            part: its,
            middle: its != null,
            open: shown,
            keeps: false,
            arrives: entry.arrives && shown,
            ground: CloudyToneFills.of(
              cloudyCalloutTone(entry.notice.variant),
              palette,
              nested: nested,
            ).rest,
            onShut: () => _leave(entry),
            child: _Notice(
              notice: entry.notice,
              nested: nested,
              first: leads,
              last: entry == last,
              open:
                  leads && (!widget.shut || several && _all) ||
                  entry.open ||
                  !_opens(entry.notice),
              heard: entry.heard,
              more: leads && several ? _count - 1 : 0,
              all: leads && several ? _all : null,
              part: leads && reasons > 0 ? part(0) : null,
              onPressed: widget.shut || (leads ? several : _all)
                  ? () => _press(entry, leads: leads && several)
                  : null,
            ),
          ),
        );
      above = above || shown;
    }
    final EdgeInsets(:left, :top, :right, :bottom) = widget.margin;
    Widget room(double height) => CloudyFold(
      open: there,
      child: SizedBox(height: height),
    );
    return CloudyOpaqueGround(
      child: CloudyPageRoom.beside(
        padding: EdgeInsets.only(left: left, right: right),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (top > 0) room(top),
            // The block keeps its corners whichever parts are on their way.
            ClipRRect(
              borderRadius: nested
                  ? CloudyRadii.allNested
                  : CloudyRadii.allBlock,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              ),
            ),
            if (bottom > 0) room(bottom),
          ],
        ),
      ),
    );
  }
}

// Whether something stands under its line, or can: a button no line has room
// for.
bool _hasReason(CloudyCallout notice) =>
    notice.title != null || notice.actions.isNotEmpty;

// Whether its line can be opened to more. One with a button and nothing else to
// say shows that at once.
bool _opens(CloudyCallout notice) => notice.title != null;

/// One notice in the block: its line, and under it the reason and the way out.
class _Notice extends StatefulWidget {
  const _Notice({
    required this.notice,
    required this.nested,
    required this.first,
    required this.last,
    required this.open,
    required this.heard,
    required this.more,
    required this.all,
    required this.part,
    required this.onPressed,
  });

  final CloudyCallout notice;
  final bool nested;
  final bool first;
  final bool last;

  /// Whether the reason shows.
  final bool open;

  /// Whether the person has pressed it since it leads.
  final bool heard;

  /// How many others there are, on the one that leads.
  final int more;

  /// Whether those show; null on one that leads nobody.
  final bool? all;

  /// The part of the way in which its reason opens, before the others; null
  /// opens it by itself.
  final (double, double)? part;

  /// Runs on a press of the line; null where there is nothing to open.
  final VoidCallback? onPressed;

  @override
  State<_Notice> createState() => _NoticeState();
}

class _NoticeState extends State<_Notice> {
  // The line keeps its state, its arrow's turn included, when it becomes one
  // that can be pressed.
  final GlobalKey _line = GlobalKey(debugLabel: 'CloudyNotices line');

  // And the notice when it takes the lead, or gives it up.
  final GlobalKey _block = GlobalKey(debugLabel: 'CloudyNotices block');

  static CloudyStand _turned(double t) => (opacity: 1, scale: 1, turn: t / 2);

  static const EdgeInsets _level = EdgeInsets.symmetric(
    vertical: CloudySpace.cut,
  );

  // PLACEHOLDER(copy)
  static String _others(int n) => n == 1 ? '1 more notice' : '$n more notices';

  // What ends the line: the arrow, and before it how many others there are.
  // Both take the line's end, so one that leaves stays where it stood.
  Widget _end(BuildContext context, {required bool opens}) {
    final p = CloudyTokens.of(context).palette;
    final size = CloudyType.row.fontSize!;
    final scale = MediaQuery.textScalerOf(context).scale(size) / size;
    const arrow = CloudySpace.between + CloudyControls.arrow;
    return Stack(
      alignment: AlignmentDirectional.topEnd,
      children: [
        // It gives its room up as it goes: words that took it at once would
        // run into it.
        CloudySwap(
          room: CloudySwapRoom.widens,
          inTurn: true,
          alignment: AlignmentDirectional.topEnd,
          focus: false,
          // With all of them in sight there is nothing left to count.
          child: widget.more > 0 && widget.all != true
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: arrow),
                  // No piece of it shows from under a button that makes way.
                  child: CloudyOneThing(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: CloudySpace.between,
                      ),
                      child: CloudyTag('+${widget.more}'),
                    ),
                  ),
                )
              : null,
        ),
        CloudySwap(
          inTurn: true,
          alignment: AlignmentDirectional.topEnd,
          focus: false,
          child: opens
              ? SizedBox(
                  width: arrow,
                  height: CloudyControls.pill * scale,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: CloudyPosed(
                      to: widget.all ?? widget.open ? 1 : 0,
                      at: _turned,
                      child: IconTheme(
                        data: IconThemeData(
                          color: p.text3,
                          size: CloudyControls.arrow,
                        ),
                        child: const CloudyIcon(CloudyIcons.chevronDown),
                      ),
                    ),
                  ),
                )
              : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final notice = widget.notice;
    final more = widget.more;
    final words = (notice.title ?? notice.body).trim();
    final reason = _hasReason(notice);
    final onPressed = widget.all != null || _opens(notice)
        ? widget.onPressed
        : null;
    final line = Column(
      key: _line,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CloudyWordsPlace(CloudyWordsSpot.top),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The pill is a little higher than the line it ends.
            Padding(padding: _level, child: CloudyCalloutMark(notice)),
            const SizedBox(width: CloudySpace.inset),
            Expanded(
              child: Padding(
                padding: _level,
                child: CloudyWordsPlace(
                  CloudyWordsSpot.first,
                  child: CloudyNoticeWords(
                    words,
                    spoken: words,
                    style: CloudyType.row.copyWith(color: p.text),
                  ),
                ),
              ),
            ),
            _KeepsRoom(
              keeps: more > 0,
              scale: MediaQuery.textScalerOf(context).scale(1),
              direction: Directionality.of(context),
              child: CloudyWordsPlace(
                CloudyWordsSpot.ending,
                child: _end(context, opens: onPressed != null),
              ),
            ),
          ],
        ),
        // The foot under a line alone; a reason stands close to its title.
        CloudyFold.inTurn(
          // It goes as the reason comes, so its way runs from the other end.
          part: switch (widget.part) {
            (final from, final to) => (1 - to, 1 - from),
            null => null,
          },
          open: !(widget.open && reason),
          child: const SizedBox(height: _foot),
        ),
      ],
    );
    const inside = EdgeInsets.fromLTRB(
      CloudySpace.inset,
      CloudySpace.notice - CloudySpace.cut,
      CloudySpace.inset,
      0,
    );
    final owned = CloudyAnnouncementOwner.reads(context);
    // The others show because the person opened the block.
    final announces = widget.first && notice.announces;
    // In a live region the words are its label, which is read first.
    final ordered = notice.actions.isNotEmpty && !owned && !announces;
    Widget fold(Key key, Widget child) => CloudyFold.inTurn(
      part: widget.part,
      key: key,
      keeps: false,
      open: widget.open,
      child: child,
    );
    final block = CloudyNoticeGround(
      key: _block,
      tone: cloudyCalloutTone(notice.variant),
      nested: widget.nested,
      child: CloudyWithButtons(
        buttons: notice.actions,
        open: widget.open,
        wrap: (button) => CloudyReadAt(2, apart: ordered, child: button),
        room: CloudyButtonRoom(
          lead: cloudyNoticeLead,
          edge: CloudySpace.nested,
          ending: CloudySpace.inset,
          top: CloudySpace.notice,
          between: 2 * CloudySpace.cut,
          level: CloudySpace.cut,
          under: _footOf(notice),
          // Under a finger the ground of the words ends as far from them as it
          // begins, and a button stands clear of it.
          gap: CloudySpace.notice,
          beside: onPressed == null,
        ),
        words: CloudySwap(
          room: CloudySwapRoom.glides,
          late: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                fit: StackFit.passthrough,
                children: [
                  // Under the words, not round them: a reader hears the reason
                  // by itself, and a link in it keeps its own press.
                  if (onPressed != null)
                    Positioned.fill(
                      child: CloudyReadAt(
                        0,
                        apart: ordered,
                        child: CloudySlot.none(
                          first: widget.first,
                          last:
                              widget.last &&
                              !(widget.open && notice.actions.isNotEmpty),
                          child: CloudyBlockRow.pressable(
                            onPressed: onPressed,
                            semanticLabel: words,
                            semanticValue: more > 0 ? _others(more) : null,
                            expanded: widget.all ?? widget.open,
                            minHeight: 0,
                            padding: EdgeInsets.zero,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  _LetsThrough(
                    key: const ValueKey('words'),
                    lets: onPressed != null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CloudyReadAt(
                          0,
                          apart: ordered && onPressed == null,
                          child: ExcludeSemantics(
                            excluding: onPressed != null,
                            child: Padding(padding: inside, child: line),
                          ),
                        ),
                        if (reason)
                          fold(
                            const ValueKey('reason'),
                            CloudyReadAt(
                              1,
                              apart: ordered,
                              child: _Reason(notice),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (reason)
                fold(
                  const ValueKey('foot'),
                  const CloudyWordsPlace(
                    CloudyWordsSpot.foot,
                    child: SizedBox(width: double.infinity),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!announces || owned) {
      // Its parts are read in their turn among themselves, not among those of
      // the notices round it.
      return Semantics(
        container: ordered,
        explicitChildNodes: ordered,
        textDirection: Directionality.of(context),
        child: block,
      );
    }
    return CloudyLiveNotice(
      notice: notice,
      label: onPressed == null ? null : words,
      heard: widget.heard,
      child: block,
    );
  }
}

/// Lets a finger through [child] to the press that lies under it.
class _LetsThrough extends SingleChildRenderObjectWidget {
  const _LetsThrough({required this.lets, required super.child, super.key});

  /// Whether a press lies under it.
  final bool lets;

  @override
  _RenderLetsThrough createRenderObject(BuildContext context) =>
      _RenderLetsThrough()..lets = lets;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLetsThrough renderObject,
  ) => renderObject.lets = lets;
}

class _RenderLetsThrough extends RenderProxyBox {
  bool lets = false;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // What says no is passed on to what lies under it. A link in the words
    // hears the finger first, so the tap is its own.
    final hit = super.hitTest(result, position: position);
    return hit && !lets;
  }
}

/// What ends a line, at its end, in the widest room it ever took: the words
/// before it break alike whether the number is there or not.
class _KeepsRoom extends SingleChildRenderObjectWidget {
  const _KeepsRoom({
    required this.keeps,
    required this.scale,
    required this.direction,
    required super.child,
  });

  /// Whether the number can come back.
  final bool keeps;

  /// The text size; another one starts anew.
  final double scale;

  final TextDirection direction;

  @override
  _RenderKeepsRoom createRenderObject(BuildContext context) =>
      _RenderKeepsRoom()..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderKeepsRoom renderObject,
  ) => renderObject.take(this);
}

class _RenderKeepsRoom extends RenderShiftedBox {
  _RenderKeepsRoom() : super(null);

  bool _keeps = false;
  double _scale = 1;
  TextDirection _direction = TextDirection.ltr;
  double _most = 0;

  void take(_KeepsRoom room) {
    if (room.keeps == _keeps &&
        room.scale == _scale &&
        room.direction == _direction) {
      return;
    }
    if (room.scale != _scale || !room.keeps) _most = 0;
    _keeps = room.keeps;
    _scale = room.scale;
    _direction = room.direction;
    markNeedsLayout();
  }

  double _wide(double own) => _keeps ? math.max(_most, own) : own;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _wide(super.computeMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _wide(super.computeMaxIntrinsicWidth(height));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final own = child!.getDryLayout(constraints.loosen());
    return constraints.constrain(Size(_wide(own.width), own.height));
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    if (_keeps) _most = math.max(_most, child.size.width);
    size = constraints.constrain(
      Size(_wide(child.size.width), child.size.height),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      _direction == TextDirection.ltr ? size.width - child.size.width : 0,
      0,
    );
  }
}

// From a notice's one line, which has a little air of its own, to the lower
// edge.
const double _foot = CloudySpace.notice - CloudySpace.cut;

double _footOf(CloudyCallout notice) =>
    notice.title == null ? _foot : CloudySpace.notice;

/// A notice's body, under the words of its title, and the room under the
/// words.
class _Reason extends StatelessWidget {
  const _Reason(this.notice);

  final CloudyCallout notice;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice.title != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              cloudyNoticeLead,
              CloudySpace.cut,
              CloudySpace.inset,
              0,
            ),
            child: CloudyWordsPlace(
              CloudyWordsSpot.second,
              child: CloudyCalloutBody(
                notice,
                style: CloudyType.note.copyWith(color: p.text2),
              ),
            ),
          ),
        SizedBox(height: _footOf(notice)),
      ],
    );
  }
}
