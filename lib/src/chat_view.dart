// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyChatView: the scroll of a chat, and the app's handle on it. The
// machine that keeps the read line in its place is chat_scroll.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/arriving_text.dart' show CloudyArrivingText;
import 'package:cloudy_xui/src/ask.dart' show CloudyAskState;
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/chat_scroll.dart';
import 'package:cloudy_xui/src/edge_strip.dart' show CloudyMenuEdge;
import 'package:cloudy_xui/src/flight.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/last_seen.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/marks.dart';
import 'package:cloudy_xui/src/message.dart' show CloudyMessage;
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpener, CloudyOpening, cloudyOpeningOf;
import 'package:cloudy_xui/src/prose.dart' show CloudyProse;
import 'package:cloudy_xui/src/question_card.dart' show CloudyQuestionCard;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/steps.dart' show CloudySteps;
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/typing_bubble.dart' show CloudyTypingBubble;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Whether a chat has messages older than those it shows.
enum CloudyOlderMessages {
  /// There are none.
  none,

  /// There are, and nobody reads them now: `onOlder` is called near the top.
  idle,

  /// They are being read.
  loading,

  /// They could not be read; a button calls `onOlder` again.
  failed,
}

/// Where a message goes that the person has just sent.
enum CloudySentPlace {
  /// To the top, with room under it that its answer fills: for a chat with a
  /// machine.
  top,

  /// Right over what stands under the chat, the typing box, and the older ones
  /// go up by as much as it needs: for a chat between people.
  end,
}

/// The words a [CloudyChatView] says by itself.
@immutable
class CloudyChatWords {
  /// Constructs the words.
  const CloudyChatWords({
    // PLACEHOLDER(copy)
    this.olderLoading = 'Older messages are loading.',
    // PLACEHOLDER(copy)
    this.olderFailed = 'Older messages could not be loaded.',
    // PLACEHOLDER(copy)
    this.tryAgain = 'Try again',
    // PLACEHOLDER(copy)
    this.waitsForAnswer = 'Waiting for your answer',
    // PLACEHOLDER(copy)
    this.waitsForAnswers = 'Waiting for your answers',
    this.waitsForLeave = 'Waiting for permission',
    // PLACEHOLDER(copy)
    this.writes = 'Writing',
  });

  /// What a screen reader says while older messages are read.
  final String olderLoading;

  /// The line over the chat when they could not be read.
  final String olderFailed;

  /// The button beside that line.
  final String tryAgain;

  /// What a `CloudyNowLine` says while a question waits.
  final String waitsForAnswer;

  /// The same for several questions.
  final String waitsForAnswers;

  /// What it says while a step waits for leave.
  final String waitsForLeave;

  /// What a screen reader hears from it while an answer comes in.
  final String writes;

  String _of(CloudyNowSays says) => switch (says) {
    CloudyNowSays.leave => waitsForLeave,
    CloudyNowSays.answer => waitsForAnswer,
    CloudyNowSays.answers => waitsForAnswers,
    CloudyNowSays.writes => writes,
  };
}

/// The app's handle on a [CloudyChatView], and what it knows of it. It tells
/// its listeners when [atEnd] or [newBelow] changes.
///
/// ```dart
/// void send(String text) {
///   final message = store.add(text);
///   setState(() {});
///   chat.sent(message.id);
/// }
/// ```
///
/// Whoever makes one disposes it. It drives one chat at a time.
class CloudyChatController extends ChangeNotifier {
  _CloudyChatViewState? _view;
  final Map<Object, ValueNotifier<bool>> _sights = {};
  bool _atEnd = true;
  bool _newBelow = false;

  /// Whether the end of the chat is in sight, or the chat goes along with it.
  bool get atEnd => _atEnd;

  /// Whether something came under the end since the reader was there. Never
  /// while they go along with it.
  bool get newBelow => _newBelow;

  /// Takes the message [id], which the person just sent, to the top, where it
  /// stands while its answer fills the room under it; from there on the chat
  /// goes along with the answer. The message may join the chat in the same
  /// frame or later. One that waits stays at the end instead, and the chat goes
  /// there, as it does for every message with [CloudySentPlace.end].
  void sent(Object id) {
    _sent.value = id;
    _go(CloudyChatRow(id, sent: true));
  }

  // The message sent last, under which what stands below the rows rides up.
  final ValueNotifier<Object?> _sent = ValueNotifier(null);

  /// Takes the chat to its end; from there it goes along with what comes.
  void toEnd() => _go(const CloudyChatEnd());

  /// Takes the chat to the message [id].
  void show(Object id) => _go(CloudyChatRow(id));

  // Asked before the view is there: it goes once it is.
  CloudyChatGoal? _early;

  void _go(CloudyChatGoal goal) {
    final chat = _view?._chat;
    if (chat == null) {
      _early = goal;
    } else {
      chat.goTo(goal);
    }
  }

  /// Whether any part of the message [id] is in sight now.
  bool inSight(Object id) => _view?._chat?.inSight(id) ?? false;

  /// [inSight] of the message [id] as something to listen to.
  ValueListenable<bool> sightOf(Object id) =>
      _sights.putIfAbsent(id, () => ValueNotifier(inSight(id)));

  final Map<Object, ValueNotifier<bool>> _ends = {};

  /// Whether the lower edge of message [id] is visible now, not whether it
  /// has ever been read. The app keeps that history. Behind another page, a
  /// sheet or a side menu it is not, until all of that has gone.
  ///
  /// The chat's viewport ends at the top of a `CloudyScreen` foot. A typing
  /// box the app lays over the chat itself cannot be detected.
  ValueListenable<bool> endSightOf(Object id) =>
      _ends.putIfAbsent(id, () => ValueNotifier(_endVisible(id)));

  bool _endVisible(Object id) =>
      (_view?._visible ?? false) && (_view?._chat?.showsEnd(id) ?? false);

  void _updateEnds() {
    if (_ends.isEmpty) return;
    final chat = (_view?._visible ?? false) ? _view?._chat : null;
    // A listener may ask for another message as soon as this one is read.
    for (final MapEntry(key: id, value: sight) in _ends.entries.toList()) {
      sight.value = chat?.showsEnd(id) ?? false;
    }
  }

  void _hear(RenderCloudyChat chat) {
    for (final MapEntry(key: id, value: sight) in _sights.entries.toList()) {
      sight.value = chat.inSight(id);
    }
    if (_atEnd == chat.atEnd && _newBelow == chat.newBelow) return;
    _atEnd = chat.atEnd;
    _newBelow = chat.newBelow;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final sight in _sights.values.followedBy(_ends.values)) {
      sight.dispose();
    }
    _sights.clear();
    _ends.clear();
    _sent.dispose();
    super.dispose();
  }
}

/// The scroll of a chat, between people or with a machine.
///
/// It opens at its end and builds only what is in sight, however long the chat
/// and however different its rows. The line that is read stays where it is,
/// whatever comes, grows or leaves above it, under it or around it, under a
/// finger too. For a reader at the end that is the end itself: where a card, a
/// line or a message there folds, gets lower or leaves, the rows over it come
/// down with it, and no room opens over the typing box. They do so for whoever
/// reads further up only where something gets lower that they have pressed, or
/// where no whole line would be left in sight.
///
/// The room under a message just sent is there until its answer has filled it
/// once.
///
/// A reader at the end goes along with an answer to its last word, whether they
/// opened the chat there or sent a message. Any scroll of theirs lets go of it,
/// and so does opening something in the chat until it is shut again; back at
/// the end, by hand or by [CloudyChatController.toEnd], they go along again.
/// What they open at the end takes the rows over it up. What comes all at once
/// and is higher than the window stops at its first line, and
/// [CloudyChatController.newBelow] says that there is more.
///
/// ```dart
/// CloudyScreen(
///   body: (context, padding) => CloudyChatView(
///     controller: chat,
///     padding: padding,
///     itemCount: messages.length,
///     idAt: (i) => messages[i].id,
///     itemBuilder: (context, i) => MessageRow(messages[i]),
///   ),
///   foot: const MessageBox(),
/// )
/// ```
///
/// Between people a message just sent stands right over the typing box, the
/// ones before it go up by as much as it needs, and what the others write comes
/// under it:
///
/// ```dart
/// sentPlace: CloudySentPlace.end,
/// ```
///
/// A chat that does not fill its page yet stands at the top of it either way.
///
/// A message sent while the other side is at work waits at the very end, under
/// [below]. The app says so with [waits] and leaves the message where it is in
/// its list; whatever comes meanwhile stands over it. Once the message waits no
/// more it stands where it was heard: after all that was there by then and
/// before all that comes later.
///
/// ```dart
/// waits: (i) => messages[i].state == CloudyMessageState.queued,
/// heardAfter: (i) => messages[i].heardAfter,
/// ```
///
/// Rows are told apart by their ids, never by their places, so messages may
/// join and leave anywhere. A row keeps no state while it is out of reach,
/// unless it holds the focus or asks to stay as in any lazy list; what it
/// writes to its [PageStorage] is there again when it comes back.
///
/// A long press on the words of a `CloudyMessage` or of an answer marks the one
/// under the finger. Its two ends can be dragged through that message or
/// answer, and a bar over it copies what is marked. An answer takes one once
/// its last letter is written. An app that has a long press of its own for its
/// messages turns [marksWords] off.
class CloudyChatView extends StatefulWidget {
  /// A chat of [itemCount] rows, oldest first.
  const CloudyChatView({
    required this.itemCount,
    required this.idAt,
    required this.itemBuilder,
    super.key,
    this.controller,
    this.padding = const EdgeInsets.symmetric(horizontal: CloudySpace.edge),
    this.gapBefore,
    this.sentPlace = CloudySentPlace.top,
    this.startAt,
    this.older = CloudyOlderMessages.none,
    this.onOlder,
    this.empty,
    this.below,
    this.waits,
    this.heardAfter,
    this.marksWords = true,
    this.words = const CloudyChatWords(),
  });

  /// How many rows there are.
  final int itemCount;

  /// The id of the row at an index: that of the message, different from every
  /// other row's and the same for as long as the message lives.
  final Object Function(int index) idAt;

  /// Builds the row at an index, over the whole width.
  final IndexedWidgetBuilder itemBuilder;

  /// The app's handle.
  final CloudyChatController? controller;

  /// The room round the rows; a `CloudyScreen` hands its body one.
  final EdgeInsets padding;

  /// The room over the row at `index`, which stands under the one at `over`:
  /// that is the one before it in the list, but for messages that had to wait.
  /// Null is [CloudySpace.part] everywhere. [CloudySpace.speaker] parts two
  /// speakers, [CloudySpace.joined] two messages of one group.
  final double Function(int index, int over)? gapBefore;

  /// Where a message goes that [CloudyChatController.sent] names. Another one
  /// moves nothing: it counts from the next message on.
  final CloudySentPlace sentPlace;

  /// The id of the row the chat opens on, at its top: the first unread one.
  /// Null opens at the end.
  final Object? startAt;

  /// Whether there are older messages.
  final CloudyOlderMessages older;

  /// Reads older messages: called when the reader comes near the top, and by
  /// the button after a failure.
  final VoidCallback? onOlder;

  /// What stands in place of the rows while there are none.
  final Widget? empty;

  /// What stands under the last row that was heard, whatever that is: a
  /// `CloudyNowLine`, the buttons of the last answer, a [CloudyTypingBubble]
  /// while somebody types, which grows into the message that takes its place.
  /// The line also says which step is at work in the `CloudySteps` among the
  /// rows; without one they say it themselves.
  final Widget? below;

  /// Whether the row at an index is a message that waits to be heard. Several
  /// wait in the order the list has them in. One that could not be sent waits
  /// for as long as this says so.
  final bool Function(int index)? waits;

  /// After which row a message that had waited was heard: the id of what stood
  /// last in the chat then, those that waited left out. Null for every other
  /// row. The view remembers it by itself for as long as it lives; an app that
  /// opens the chat again keeps this one value with the message.
  final Object? Function(int index)? heardAfter;

  /// Whether a long press marks words of a message or an answer, to be copied.
  /// False leaves the long press on them to the app.
  final bool marksWords;

  /// The words the view says by itself.
  final CloudyChatWords words;

  @override
  State<CloudyChatView> createState() => _CloudyChatViewState();
}

class _CloudyChatViewState extends State<CloudyChatView>
    with TickerProviderStateMixin {
  final CloudyChatScrollController _scroll = CloudyChatScrollController();
  final GlobalKey _column = GlobalKey(debugLabel: 'CloudyChatView column');
  final PageStorageBucket _storage = PageStorageBucket();
  late final CloudyGlide _veil = CloudyGlide(vsync: this, value: 1);
  late final CloudyGlide _emptied = CloudyGlide(
    vsync: this,
    value: widget.itemCount == 0 ? 1 : 0,
  )..addListener(_emptySeen);

  // Kept while it fades out for the first rows.
  late Widget? _empty = widget.itemCount == 0 ? widget.empty : null;

  // The rows, and what stands in their place, are never read through each
  // other.
  late final _Shown _shown = _Shown(_veil, _emptied, () => _empty != null);

  RenderCloudyChat? get _chat =>
      _column.currentContext?.findRenderObject() as RenderCloudyChat?;

  @override
  void initState() {
    super.initState();
    _now
      ..onChanged = _look
      ..roomOver = _roomOver
      ..isOver = ((over, row) => _chat?.isOver(over, row) ?? true)
      ..hides = ((box, place) => _chat?.hides(box, place) ?? false)
      // The last word is written without a layout, and the room for the next
      // line goes with it.
      ..addListener(() => _chat?.markNeedsLayout());
    _sort();
    _date();
    _hearTyping();
    _join(widget.controller);
  }

  // The rows as they stand: which one of the app's list is where, how many of
  // them were heard, and the others behind these.
  List<int>? _order;
  int _heard = 0;

  // After which row each message was heard that waited in this view.
  final Map<Object, Object> _after = {};
  List<Object> _line = const [];
  Set<Object> _waiting = const {};

  int _at(int row) => _order?[row] ?? row;

  void _sort() {
    final CloudyChatView(:itemCount, :idAt, :waits, :heardAfter) = widget;
    if (waits == null && heardAfter == null) {
      _order = null;
      _heard = itemCount;
      return;
    }
    final ids = [for (var i = 0; i < itemCount; i++) idAt(i)];
    final there = {...ids};
    final waiting = <int>[];
    // Whoever stood last when they were taken; one that has left since hands
    // that on to the one before it.
    Object? standing(Object? id) {
      var at = _line.indexOf(id ?? _line);
      while (at >= 0 && !there.contains(_line[at])) {
        at--;
      }
      return at < 0 ? null : _line[at];
    }

    var last = standing(_line.lastOrNull);
    _after.removeWhere((id, _) => !there.contains(id));
    for (final id in [..._after.keys]) {
      if (there.contains(_after[id])) continue;
      final now = standing(_after[id]);
      now == null ? _after.remove(id) : _after[id] = now;
    }
    final heard = <int>[];
    final late = <Object, List<int>>{};
    for (final (i, id) in ids.indexed) {
      if (waits?.call(i) ?? false) {
        _after.remove(id);
        waiting.add(i);
        continue;
      }
      if (_waiting.contains(id) && last != null) {
        _after[id] = last;
        last = id;
      }
      final after = _after[id] ?? heardAfter?.call(i);
      after != null && after != id && there.contains(after)
          ? (late[after] ??= []).add(i)
          : heard.add(i);
    }
    final order = <int>[];
    void put(int i) {
      order.add(i);
      late.remove(ids[i])?.forEach(put);
    }

    heard.forEach(put);
    // Two that name each other, or one that waits itself: where the app has it.
    while (late.isNotEmpty) {
      late.remove(late.keys.first)!.forEach(put);
    }
    _heard = order.length;
    _line = [for (final i in order) ids[i]];
    _waiting = {for (final i in waiting) ids[i]};
    _order = order..addAll(waiting);
    if (_waiting.contains(_behind.value)) _behind.value = null;
  }

  // What the line can say by itself: a question that waits, or an answer that
  // comes in. Either stands at the end of what was heard; the rows of it are
  // looked at once a frame has built them.
  bool _looking = false;
  void _look() {
    if (_looking) return;
    _looking = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      if (!mounted) return;
      _now.finds = switch (_chat?.lastHeard(_lookedAt)) {
        final last? => _findIn(last),
        null => null,
      };
    });
  }

  static const int _lookedAt = 3;

  static RenderBox? _writtenIn(Element row) {
    RenderBox? found;
    void look(Element at) {
      switch (at.widget) {
        case _ when found != null:
          return;
        case CloudyArrivingText(arriving: true):
          found = at.renderObject as RenderBox?;
        // It is not inside one of these.
        case CloudyQuestionCard() ||
            CloudyArrivingText() ||
            CloudySteps() ||
            CloudyMessage() ||
            CloudyProse():
          return;
        case _:
          at.visitChildren(look);
      }
    }

    look(row);
    return found;
  }

  static CloudyNowSays? _findIn(Iterable<Element> rows) {
    var open = 0;
    var writes = false;
    void look(Element at) {
      switch (at.widget) {
        case CloudyQuestionCard(
          :final questions,
          readOnly: false,
          state: CloudyAskState.open || CloudyAskState.refused,
        ):
          open += questions.length;
        case CloudyArrivingText(arriving: true):
          writes = true;
        // Neither is inside one of these.
        case CloudyQuestionCard() ||
            CloudyArrivingText() ||
            CloudySteps() ||
            CloudyMessage() ||
            CloudyProse():
          return;
        case _:
          at.visitChildElements(look);
      }
    }

    rows.forEach(look);
    return switch (open) {
      0 => writes ? CloudyNowSays.writes : null,
      1 => CloudyNowSays.answer,
      _ => CloudyNowSays.answers,
    };
  }

  void _join(CloudyChatController? controller) {
    if (controller == null) return;
    assert(
      controller._view == null || identical(controller._view, this),
      'A CloudyChatController drives one CloudyChatView at a time.',
    );
    controller._view = this;
    controller._sent.addListener(_ride);
    _ride();
  }

  // The message under which the line rides up: none that waits, which stands
  // under the line.
  final ValueNotifier<Object?> _behind = ValueNotifier(null);
  void _ride() {
    final sent = widget.controller?._sent.value;
    if (!_waiting.contains(sent)) _behind.value = sent;
  }

  void _leave(CloudyChatController? controller) {
    if (!identical(controller?._view, this)) return;
    controller!
      .._view = null
      .._sent.removeListener(_ride);
    // A controller can change during build, before listeners may rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (controller._view != null) return;
      controller._updateEnds();
      for (final sight in controller._sights.values.toList()) {
        sight.value = false;
      }
    });
  }

  List<ModalRoute<Object?>> _routes = const [];
  List<ValueListenable<bool>> _menus = const [];
  final _leaving = <Animation<double>>{};
  bool _active = false;
  bool get _visible =>
      _active &&
      !_menus.any((shown) => shown.value) &&
      _leaving.every((animation) => animation.isDismissed) &&
      _routes.every(
        (route) =>
            route.isCurrent &&
            !route.offstage &&
            (route.animation?.isCompleted ?? true) &&
            (route.secondaryAnimation?.isDismissed ?? true),
      );

  void _unwatch() {
    for (final route in _routes) {
      route.animation?.removeStatusListener(_turned);
      route.secondaryAnimation?.removeStatusListener(_turned);
    }
    for (final menu in _menus) {
      menu.removeListener(_menued);
    }
    for (final animation in _leaving) {
      animation.removeStatusListener(_turned);
    }
    _leaving.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unwatch();
    _routes = CloudyOpener.routesAround(context);
    for (final route in _routes) {
      route.animation?.addStatusListener(_turned);
      route.secondaryAnimation?.addStatusListener(_turned);
    }
    _menus = CloudyMenuEdge.menusOver(context);
    for (final menu in _menus) {
      menu.addListener(_menued);
    }
    _active = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    _checkCover = _active;
    _sight();
  }

  // A page that keeps the one below still gives it no secondary animation.
  // Watch the exit itself through the route scope that lasts until dismissal.
  bool _checkCover = true;
  void _watchCover() {
    _checkCover = false;
    for (final route in _routes) {
      final nav = route.navigator;
      if (!route.isCurrent || nav == null) continue;
      for (final node in nav.focusNode.children) {
        final at = node.context;
        if (at == null || !at.mounted) continue;
        final other = ModalRoute.of(at);
        if (other == null || other.navigator != nav || other.isActive) continue;
        final exit = other.animation;
        if (exit != null && !exit.isDismissed && _leaving.add(exit)) {
          exit.addStatusListener(_turned);
        }
      }
    }
  }

  void _turned(AnimationStatus status) => _sight();

  // A menu may say that it has gone once the last picture is out.
  void _menued() {
    _sight();
    if (_checking) SchedulerBinding.instance.ensureVisualUpdate();
  }

  bool _checking = false;
  void _sight() {
    if (!mounted || _checking || widget.controller == null) return;
    if (!_checkCover && widget.controller!._ends.isEmpty) return;
    _checking = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (!mounted) return;
      if (_checkCover) _watchCover();
      widget.controller?._updateEnds();
    });
  }

  // The last rows that were heard, and which of them have come in this frame:
  // whoever comes in one of these has words nobody has seen.
  Set<Object>? _ends;
  void _date() {
    final had = _ends;
    final ends = _ends = {
      for (var row = _heard - 1; row >= 0 && row >= _heard - _lookedAt; row--)
        widget.idAt(_at(row)),
    };
    if (had == null) return;
    final fresh = ends.takeWhile((id) => !had.contains(id)).toSet();
    if (fresh.isEmpty) return;
    _now.fresh = fresh;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _now.fresh = const {},
    );
  }

  double _roomOver() {
    if (_heard < 2) return CloudySpace.speaker;
    return widget.gapBefore?.call(_at(_heard - 1), _at(_heard - 2)) ??
        CloudySpace.part;
  }

  @override
  void didUpdateWidget(CloudyChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final order = _order;
    _sort();
    _date();
    _marks.rowsChanged();
    final worn = _seen.last;
    final depth = _seen.depth;
    final stands =
        _seen.isEmpty ||
        (worn != null &&
            depth != null &&
            depth < widget.itemCount &&
            widget.idAt(_at(widget.itemCount - 1 - depth)) == worn);
    // A row that wore the check and no longer stands where it did may have
    // handed it to another one, without a message telling so.
    if (oldWidget.itemCount != widget.itemCount ||
        !listEquals(order, _order) ||
        !stands) {
      _seen.look();
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      _leave(oldWidget.controller);
      _join(widget.controller);
    }
    if (oldWidget.older != widget.older ||
        oldWidget.itemCount != widget.itemCount) {
      _asked = false;
    }
    _hearTyping();
    if (oldWidget.below != null && widget.below == null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _now.lookForLine();
      });
    }
    final (had, has) = (oldWidget.itemCount > 0, widget.itemCount > 0);
    if (!has) _empty = widget.empty;
    if (had == has) return;
    _emptied.go(context, has ? 0 : 1, moves: false);
  }

  // The bubble while somebody types, and a moment longer: their message may
  // come a little after the word that they type no more, and grows out of it
  // then.
  CloudyTypingBubble? _typing;
  Timer? _typed;
  Object? _lastHeard;
  static const Duration _waitsForWords = Duration(milliseconds: 250);

  static CloudyTypingBubble? _typingOf(CloudyChatView view) =>
      switch (view.below) {
        final CloudyTypingBubble typing => typing,
        _ => null,
      };

  Object? get _heardLast => _heard == 0 ? null : widget.idAt(_at(_heard - 1));

  void _hearTyping() {
    final said = _heardLast != _lastHeard;
    _lastHeard = _heardLast;
    final typing = _typingOf(widget);
    if (typing != null || said || widget.below != null) {
      _typed?.cancel();
      _typed = null;
      _typing = typing;
    } else if (_typing != null) {
      _typed ??= Timer(_waitsForWords, () {
        _typed = null;
        setState(() => _typing = null);
      });
    }
  }

  // What stands under the rows now.
  Widget? get _under => widget.below ?? _typing;

  void _emptySeen() {
    if (_emptied.moving || _emptied.value > 0 || _empty == null) return;
    setState(() => _empty = null);
  }

  void _unveil() => _veil
    ..hold(0)
    ..go(context, 1, moves: false);

  @override
  void dispose() {
    _unwatch();
    _leave(widget.controller);
    _marks.dispose();
    _typed?.cancel();
    _seen.dispose();
    _now.dispose();
    _behind.dispose();
    _veil.dispose();
    _emptied.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Older messages were asked for and nothing has changed since.
  bool _asked = false;
  bool _telling = false;

  // How many rows from the first one the reader is when older ones are read.
  static const int _nearTop = 6;

  // The layout has found new places; whoever listens may build, which a layout
  // may not cause.
  void _laid() {
    if (widget.below != null) _look();
    if (_telling) return;
    _telling = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _telling = false;
      final chat = _chat;
      if (!mounted || chat == null) return;
      chat.onLeap = _unveil;
      if (widget.controller case final controller?) {
        if (controller._early case final goal?) {
          controller._early = null;
          chat.goTo(goal);
        }
        controller._hear(chat);
      }
      final first = chat.firstIndex;
      if (widget.older == CloudyOlderMessages.idle &&
          !_asked &&
          first != null &&
          first <= _nearTop) {
        _asked = true;
        widget.onOlder?.call();
      }
    });
  }

  void _hearPointer(PointerEvent event) => _chat?.hearPointer(event);

  // The words that are marked in one of the rows.
  late final CloudyMarks _marks = CloudyMarks(
    vsync: this,
    rows: () => Iterable.generate(widget.itemCount, widget.idAt),
    chat: () => _chat,
    position: () => _scroll.position as CloudyChatPosition,
  );

  // The message read last, which alone wears the check.
  late final CloudyLastSeen _seen = CloudyLastSeen(
    () => Iterable.generate(
      widget.itemCount,
      (i) => widget.idAt(_at(widget.itemCount - 1 - i)),
    ),
  );

  // The step at work, which the line under the rows says.
  late final CloudyStepsNow _now = CloudyStepsNow()
    ..lined.value = widget.below != null;

  Widget? get _below => switch (_under) {
    null => null,
    final below => CloudyBelowChat(now: _now, child: below),
  };

  @override
  Widget build(BuildContext context) {
    final gap = widget.gapBefore;
    _now.wordsOf = widget.words._of;
    final still = cloudyReduceMotion(context);
    final older = widget.itemCount == 0
        ? null
        : switch (widget.older) {
            CloudyOlderMessages.loading => CloudySwap(
              room: CloudySwapRoom.glides,
              inTurn: true,
              state: widget.older,
              child: _OlderLoading(widget.words),
            ),
            CloudyOlderMessages.failed => CloudySwap(
              room: CloudySwapRoom.glides,
              inTurn: true,
              state: widget.older,
              child: _OlderFailed(widget.words, onAgain: widget.onOlder),
            ),
            _ => null,
          };
    final column = PageStorage(
      bucket: _storage,
      child: NotificationListener<CloudyOpenedByHand>(
        onNotification: (notification) {
          _chat?.openedByHand(
            notification.part,
            turns: notification.widget is CloudyQuestionCard,
          );
          return true;
        },
        child: Listener(
          onPointerDown: _hearPointer,
          onPointerMove: _hearPointer,
          onPointerUp: _hearPointer,
          onPointerCancel: _hearPointer,
          child: CloudyMarksLayer(
            marks: widget.marksWords ? _marks : null,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(scrollbars: false),
              child: CloudyListEnds(
                child: Scrollable(
                  axisDirection: AxisDirection.up,
                  controller: _scroll,
                  viewportBuilder: (context, offset) => CloudyChatColumn(
                    key: _column,
                    position: offset as CloudyChatPosition,
                    count: widget.itemCount,
                    heard: _heard,
                    idAt: (row) => widget.idAt(_at(row)),
                    builder: (context, row) => CloudyMarksScope(
                      marks: widget.marksWords ? _marks : null,
                      child: widget.itemBuilder(context, _at(row)),
                    ),
                    gapBefore: gap == null
                        ? (_) => CloudySpace.part
                        : (row) => gap(_at(row), _at(row - 1)),
                    padding: widget.padding,
                    sentAtEnd: widget.sentPlace == CloudySentPlace.end,
                    startAt: widget.startAt,
                    still: still,
                    runs: TickerMode.valuesOf(context).enabled,
                    veil: _shown,
                    vsync: this,
                    onLaid: _laid,
                    onSight: _sight,
                    writtenIn: _writtenIn,
                    writes: () => _now.eye.writer != null,
                    older: older,
                    typing: _typing,
                    below: switch (_below) {
                      // A bubble stays where it is, and the message flies over
                      // it.
                      final below?
                          when widget.controller != null && _typing == null =>
                        CloudyFlightTail(behind: _behind, child: below),
                      final below => below,
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final empty = _empty;
    return Stack(
      fit: StackFit.expand,
      children: [
        CloudyStepsNowScope(
          now: _now,
          child: CloudyLastSeenScope(seen: _seen, child: column),
        ),
        if (empty != null)
          IgnorePointer(
            ignoring: widget.itemCount > 0,
            child: ValueListenableBuilder(
              valueListenable: _emptied,
              builder: (context, seen, child) =>
                  Opacity(opacity: (2 * seen - 1).clamp(0, 1), child: child),
              // Over a keyboard it can be higher than the room there is.
              child: _Middle(
                opening: cloudyOpeningOf(context),
                child: SingleChildScrollView(
                  padding: widget.padding,
                  child: empty,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Centers its child in what shows of the page: one that still grows out of its
/// row has its middle far below the row's.
class _Middle extends SingleChildRenderObjectWidget {
  const _Middle({required this.opening, required Widget super.child});

  final CloudyOpening? opening;

  @override
  _RenderMiddle createRenderObject(BuildContext context) =>
      _RenderMiddle(opening);

  @override
  void updateRenderObject(BuildContext context, _RenderMiddle renderObject) =>
      renderObject.take(opening);
}

class _RenderMiddle extends RenderPositionedBox {
  _RenderMiddle(this._opening);

  CloudyOpening? _opening;

  void take(CloudyOpening? opening) {
    if (identical(opening, _opening)) return;
    if (attached) {
      _opening?.removeListener(markNeedsPaint);
      opening?.addListener(markNeedsPaint);
    }
    _opening = opening;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opening?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _opening?.removeListener(markNeedsPaint);
    super.detach();
  }

  Offset get _at {
    final Offset(:dx, :dy) = (child!.parentData! as BoxParentData).offset;
    final room = _opening?.roomFor(this) ?? size.height;
    return Offset(dx, math.max(0, dy - (size.height - room) / 2));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.paintChild(child!, offset + _at);
}

/// How much of the rows is seen: nothing until what stood in their place has
/// gone.
class _Shown implements ValueListenable<double> {
  const _Shown(this._veil, this._emptied, this._hasEmpty);

  final CloudyGlide _veil;
  final CloudyGlide _emptied;
  final ValueGetter<bool> _hasEmpty;

  @override
  double get value =>
      _veil.value *
      (_hasEmpty() ? (1 - 2 * _emptied.value).clamp(0.0, 1.0) : 1);

  @override
  void addListener(VoidCallback listener) {
    _veil.addListener(listener);
    _emptied.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _veil.removeListener(listener);
    _emptied.removeListener(listener);
  }
}

/// Still bars in the shape of what is on its way.
class _OlderLoading extends StatelessWidget {
  const _OlderLoading(this.words);

  final CloudyChatWords words;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    Widget bar(double share) => FractionallySizedBox(
      widthFactor: share,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface1,
          borderRadius: CloudyRadii.allPill,
        ),
        child: const SizedBox(height: CloudySpace.part),
      ),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: words.olderLoading,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CloudySpace.inset,
          vertical: CloudySpace.between,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: CloudySpace.between,
          children: [bar(0.92), bar(0.86), bar(0.48)],
        ),
      ),
    );
  }
}

class _OlderFailed extends StatelessWidget {
  const _OlderFailed(this.words, {required this.onAgain});

  final CloudyChatWords words;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) => CloudyChatNote(
    words.olderFailed,
    action: words.tryAgain,
    onAction: onAgain,
  );
}

/// A sentence between two messages with a button at its end. Internal.
class CloudyChatNote extends StatelessWidget {
  /// Constructs the note.
  const CloudyChatNote(
    this.words, {
    required this.action,
    required this.onAction,
    super.key,
    this.busy = false,
  });

  /// The sentence.
  final String words;

  /// The word on the button.
  final String action;

  /// Runs on a press.
  final FutureOr<void> Function()? onAction;

  /// Whether the button's work goes on.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.allBlock,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          CloudySpace.inset,
          CloudySpace.nested,
          CloudySpace.nested,
          CloudySpace.nested,
        ),
        child: Row(
          spacing: CloudySpace.inset,
          children: [
            Expanded(
              child: Text(
                words,
                style: CloudyType.note.copyWith(color: p.text3),
              ),
            ),
            CloudyButton(
              label: action,
              loading: busy,
              variant: CloudyButtonVariant.secondary,
              onPressed: onAction == null ? null : () => onAction!(),
            ),
          ],
        ),
      ),
    );
  }
}
