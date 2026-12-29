// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Marking words in a chat: a long press marks a word of one message or one
// answer, its two ends are dragged through that one, and a bar copies it.
//
// The words are Flutter's own selectable texts, which draw their ground. What
// leads them is here, because a SelectionArea takes taps, sideways drags, the
// focus and a double tap, and never moves the list it stands in. An end is a
// place in a text and never one on the screen, so the chat may scroll under it.
//
// The press is heard beside the gesture arena: one more in there would cost a
// drag that is alone in it its first pixels. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle, SceneBuilder, lerpDouble;

import 'package:cloudy_xui/src/callout.dart' show CloudyCallout;
import 'package:cloudy_xui/src/card.dart' show CloudyCard;
import 'package:cloudy_xui/src/chat_scroll.dart' show CloudyChatPosition;
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyPlainWords;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/in_turn.dart' show CloudyComes;
import 'package:cloudy_xui/src/permission_card.dart' show CloudyPermissionCard;
import 'package:cloudy_xui/src/press.dart' show cloudyTakenPointer;
import 'package:cloudy_xui/src/pressable.dart' show CloudyBlockRow;
import 'package:cloudy_xui/src/question_card.dart' show CloudyQuestionCard;
import 'package:cloudy_xui/src/steps.dart' show CloudySteps;
import 'package:cloudy_xui/src/steps_now.dart'
    show cloudyChatRowIdOf, cloudyChatRowOf;
import 'package:cloudy_xui/src/text_bar.dart';
import 'package:cloudy_xui/src/words_joined.dart';
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show
        Clipboard,
        ClipboardData,
        DefaultProcessTextService,
        ProcessTextAction,
        ProcessTextService,
        SystemChannels;
import 'package:material_ui/material_ui.dart';

/// Whether [part] is drawn in [at], or would be if that were scrolled to it.
/// Internal.
bool cloudyDraws(RenderObject at, RenderObject part) {
  if (at is RenderSliver) return true;
  if (at is! RenderIndexedStack) return at.paintsChild(part);
  var draws = false;
  at.visitChildrenForSemantics((one) => draws |= identical(one, part));
  return draws;
}

/// Hands the marks of a chat to its rows. Internal.
class CloudyMarksScope extends InheritedWidget {
  /// Shares [marks] in [child].
  const CloudyMarksScope({
    required this.marks,
    required super.child,
    super.key,
  });

  /// The chat's marks; null where none are made.
  final CloudyMarks? marks;

  /// Those of the chat round [context].
  static CloudyMarks? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyMarksScope>()?.marks;

  @override
  bool updateShouldNotify(CloudyMarksScope oldWidget) =>
      !identical(marks, oldWidget.marks);
}

/// Lets the words in [child] be marked where a chat takes marks: those of one
/// message or of one answer. The outermost one in a row does it alone.
/// Internal.
class CloudyMarkable extends StatefulWidget {
  /// Constructs the widget.
  const CloudyMarkable({required this.child, super.key, this.writes});

  /// Whether the words are still being written; null for words that are not.
  final ValueGetter<bool>? writes;

  /// What holds the words.
  final Widget child;

  @override
  State<CloudyMarkable> createState() => _CloudyMarkableState();
}

class _CloudyMarkableState extends State<CloudyMarkable>
    with AutomaticKeepAliveClientMixin {
  late final CloudyWordsJoiner _words = CloudyWordsJoiner(
    () => _box,
    marks: true,
  );
  CloudyMarks? _marks;
  _Mark? _mark;

  // Its row stays built for as long as the mark stands.
  @override
  bool get wantKeepAlive => _mark?.stands ?? false;

  RenderBox get _box => context.findRenderObject()! as RenderBox;

  /// The texts that can be marked: nobody means one that is not to be seen.
  List<Selectable> get _texts => _seenOf(_words.texts);

  List<Selectable> _seenOf(List<Selectable> all) {
    final hidden = <RenderParagraph>[];
    void look(RenderObject at, {bool hides = false}) {
      if (hides && at is RenderParagraph) hidden.add(at);
      _within(at, (part) => look(part, hides: hides || !cloudyDraws(at, part)));
    }

    look(_box);
    if (hidden.isEmpty) return all;
    return [
      for (final text in all)
        if (!hidden.any((one) => one.selectableBelongsToParagraph(text))) text,
    ];
  }

  /// Visits what is in [at], but for what has words of its own.
  static void _within(RenderObject at, RenderObjectVisitor visit) =>
      at.visitChildren((part) {
        if (!CloudyApart.isAt(part)) visit(part);
      });

  void _take(_Mark? mark) {
    _mark = mark;
    _tint(mark?.seen.value ?? 1);
    if (_box case final _RenderRegion box) box.isMarked = mark != null;
    _box.markNeedsPaint();
    updateKeepAlive();
  }

  // In a card or a step the words are part of something that is pressed or
  // answered, and what lies in a selection already is part of that.
  bool get _isFree {
    if (context.dependOnInheritedWidgetOfExactType<SelectionRegistrarScope>() !=
        null) {
      return false;
    }
    var free = true;
    context.visitAncestorElements((above) {
      free = switch (above.widget) {
        CloudySteps() ||
        CloudyQuestionCard() ||
        CloudyPermissionCard() ||
        CloudyCallout() ||
        CloudyCard() ||
        CloudyBlockRow() => false,
        _ => true,
      };
      return free && above.widget is! CloudyMarksScope;
    });
    return free;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = CloudyMarksScope.maybeOf(context);
    final marks = scope != null && _isFree ? scope : null;
    if (identical(marks, _marks)) return;
    _marks?._leave(this);
    _marks = marks;
  }

  @override
  void dispose() {
    _marks?._leave(this);
    _words.dispose();
    super.dispose();
  }

  List<RenderParagraph> get _paragraphs {
    final found = <RenderParagraph>[];
    void look(RenderObject at) {
      if (at is RenderParagraph && at.registrar != null) found.add(at);
      _within(at, look);
    }

    look(_box);
    return found;
  }

  static String _saidIn(RenderParagraph text) =>
      text.text.toPlainText(includeSemanticsLabels: false);

  /// The paragraphs that say something, each by itself, or all that came in
  /// turn together.
  List<_Block> get _blocks {
    final found = <_Block>[];
    void look(RenderObject at, List<RenderParagraph>? turn) {
      if (at is RenderParagraph &&
          at.registrar != null &&
          _saidIn(at).isNotEmpty) {
        turn == null ? found.add((texts: [at], more: false)) : turn.add(at);
      }
      var within = turn;
      if (at case RenderMetaData(metaData: CloudyComes(:final more))
          when turn == null) {
        found.add((texts: within = [], more: more));
      }
      _within(at, (child) => look(child, within));
    }

    look(_box, null);
    return found;
  }

  /// All that stands in the texts, whatever of it is marked. It is read off the
  /// page itself, so it is there before [_texts] are.
  List<_Said> get _all => [
    for (final (:texts, :more) in _blocks)
      (words: [for (final text in texts) _saidIn(text)], more: more),
  ];

  /// Whether some of the words are in none of [_texts] yet: Flutter hears of a
  /// text that has several holders round it some pictures after it is there,
  /// and long code comes in turn.
  bool get _isLate {
    final blocks = _blocks;
    if (blocks.any((block) => block.more)) return true;
    final all = blocks.expand((block) => block.texts);
    return _words.texts.length <
        all.fold<int>(0, (count, text) => count + _partsOf(text));
  }

  /// Whether [text] can be marked by now.
  bool _knows(RenderParagraph text) =>
      _texts.any(text.selectableBelongsToParagraph);

  /// How many [_texts] there are in [text]: what stands in it for a drawing
  /// parts it.
  static int _partsOf(RenderParagraph text) =>
      _saidIn(text)
          .split(String.fromCharCode(PlaceholderSpan.placeholderCodeUnit))
          .where((part) => part.isNotEmpty)
          .length;

  RenderParagraph? _paragraphOf(Selectable text) => _paragraphs
      .where((paragraph) => paragraph.selectableBelongsToParagraph(text))
      .firstOrNull;

  /// The text that is seen at [place] on the screen.
  RenderParagraph? _paragraphAt(Offset place) {
    final hit = BoxHitTestResult();
    _box.hitTest(hit, position: _box.globalToLocal(place));
    if (hit.path.any((entry) => CloudyApart.isAt(entry.target))) return null;
    for (final entry in hit.path) {
      if (entry.target case final RenderParagraph text
          when text.registrar != null) {
        return text;
      }
    }
    return null;
  }

  /// Whether a word of [text] is right under [place], and no blank ground.
  static bool _hasWord(RenderParagraph text, Offset place) {
    final at = text.globalToLocal(place);
    final word = text.getWordBoundary(text.getPositionForOffset(at));
    final says = text.text.toPlainText(includeSemanticsLabels: false);
    if (cloudyPlainWords(word.textInside(says)).trim().isEmpty) return false;
    return text
        .getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
          boxHeightStyle: BoxHeightStyle.max,
        )
        .any((box) => box.toRect().contains(at));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_marks == null) return widget.child;
    _ground = TextSelectionTheme.of(context).selectionColor;
    return _Region(
      region: this,
      child: SelectionContainer(delegate: _words, child: widget.child),
    );
  }

  Color? _ground;

  /// Draws the ground of the mark as far as it is [seen].
  void _tint(double seen) {
    final ground = _ground;
    if (ground == null) return;
    final color = ground.withValues(alpha: ground.a * seen.clamp(0, 1));
    for (final text in _paragraphs) {
      text.selectionColor = color;
    }
  }
}

class _Region extends SingleChildRenderObjectWidget {
  const _Region({required this.region, required super.child});

  // The state's own, which the box never outlives.
  final _CloudyMarkableState region;

  @override
  _RenderRegion createRenderObject(BuildContext context) =>
      _RenderRegion(region);
}

/// Hears the fingers on the words without a gesture of its own, and says where
/// they are to the bar over them.
///
/// Marked, it is a picture of its own: no text in it changes without one of its
/// layers, so a scene that keeps them all says that nothing has.
class _RenderRegion extends RenderProxyBox {
  _RenderRegion(this._region);

  final _CloudyMarkableState _region;

  /// Whether a mark stands in it, or is on its way out.
  bool get isMarked => _isMarked;
  bool _isMarked = false;
  set isMarked(bool value) {
    if (value == _isMarked) return;
    _isMarked = value;
    _stirs = true;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => _isMarked;

  @override
  OffsetLayer updateCompositedLayer({required OffsetLayer? oldLayer}) =>
      oldLayer ?? _RegionLayer(() => _stirs = true);

  // Whether a text may be another one since [looked]. A row out of sight draws
  // nothing, and tells of a change by asking to be laid out or drawn. It asks
  // once, so until it is, any other change goes unheard.
  bool _stirs = true;
  bool _unlaid = true;
  bool _undrawn = true;

  // Whether a text in it is laid out and not drawn, or could change unheard
  // while the row is out of sight.
  bool _hides = false;
  bool _muffles = false;

  /// Whether its texts are surely those that were [looked] at last.
  bool get isStill =>
      !_stirs && !_hides && (!_muffles || (layer?.attached ?? false));

  /// Its texts have been looked through: there are [count].
  void looked(int count) {
    if (!_stirs) return;
    _hides = _muffles = false;
    var stand = 0;
    void look(
      RenderObject at, {
      bool hidden = false,
      bool apart = false,
      bool muffled = false,
    }) {
      if (at is RenderParagraph && at.registrar != null) {
        stand += _CloudyMarkableState._partsOf(at);
        _hides |= hidden;
        _muffles |= muffled;
      }
      final some = at is RenderViewportBase || at is RenderIndexedStack;
      _CloudyMarkableState._within(at, (child) {
        final own = apart || child.isRepaintBoundary;
        look(
          child,
          hidden: hidden || some || !at.paintsChild(child),
          apart: own,
          muffled: muffled || own && _keepsSize(child),
        );
      });
    }

    look(this);
    _stirs = _unlaid || _undrawn || stand != count;
  }

  // Whether [part] keeps its size whatever is in it, so that nothing round it
  // is laid out anew with it.
  static bool _keepsSize(RenderObject part) =>
      part is! RenderBox || part.constraints.isTight || part.sizedByParent;

  @override
  void markNeedsLayout() {
    _stirs = _unlaid = true;
    super.markNeedsLayout();
  }

  @override
  void markNeedsPaint() {
    _stirs = _undrawn = true;
    super.markNeedsPaint();
  }

  @override
  void performLayout() {
    super.performLayout();
    _unlaid = false;
    _region._mark?.laid = true;
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) =>
      _region._marks?._hear(_region, event);

  @override
  void paint(PaintingContext context, Offset offset) {
    _undrawn = false;
    super.paint(context, offset);
    final mark = _region._mark;
    if (mark == null || !mark.isWhole) return;
    context.pushLayer(
      LeaderLayer(link: mark.words, offset: offset),
      (_, _) {},
      Offset.zero,
    );
  }
}

/// Tells when something in it is drawn anew. A scene takes one in which nothing
/// is as it was.
class _RegionLayer extends OffsetLayer {
  _RegionLayer(this._drawn);

  final VoidCallback _drawn;

  @override
  void addToScene(SceneBuilder builder) {
    _drawn();
    super.addToScene(builder);
  }
}

/// Paragraphs that came together, and whether more are to follow the last.
typedef _Block = ({List<RenderParagraph> texts, bool more});

/// What such a block says.
typedef _Said = ({List<String> words, bool more});

/// A text on the page: the block and the paragraph it is in, and which part of
/// that it is.
typedef _Place = ({int block, int paragraph, int part});

/// The marked words of one message or answer, and how much of them is seen.
class _Mark {
  _Mark(this.region, TickerProvider vsync)
    : seen = CloudyGlide(vsync: vsync, spring: CloudyMotion.fingerDown),
      bar = CloudyGlide(vsync: vsync, spring: CloudyMotion.fingerDown),
      _known = region._words.texts,
      _all = region._all {
    _texts = region._seenOf(_known);
    seen.addListener(() => region._tint(seen.value));
  }

  final _CloudyMarkableState region;

  /// How much of the mark and its ends is seen, and how much of the bar.
  final CloudyGlide seen;
  final CloudyGlide bar;

  /// Tells when either of them changes.
  late final Listenable drawn = Listenable.merge([seen, bar]);

  /// Whether it is on its way in or there, and not on its way out.
  bool stands = true;

  /// Whether another app has had the words: the ground stays, the ends and the
  /// bar are gone for good.
  bool handed = false;

  /// How much of the ends is seen, as far as they are in sight.
  double get endsSeen => handed ? math.min(seen.value, bar.value) : seen.value;

  /// Finds the bar.
  final GlobalKey barKey = GlobalKey();

  /// How high the bar gets with the list behind its dots open; null while there
  /// is no bar and while that list is open.
  double? get tallest {
    ContainerRenderObjectMixin<RenderBox, ToolbarItemsParentData>? row;
    void look(RenderObject at) {
      if (at is ContainerRenderObjectMixin<RenderBox, ToolbarItemsParentData>) {
        row = at;
      } else {
        at.visitChildren(look);
      }
    }

    final bar = barKey.currentContext?.findRenderObject();
    if (bar == null) return null;
    look(bar);
    // The dots come first, whether they are needed or not.
    final dots = row?.firstChild;
    if (row == null || dots == null || !dots.hasSize) return null;
    bool shows(RenderBox part) =>
        (part.parentData! as ToolbarItemsParentData).shouldPaint;
    if (!shows(dots)) return _BarPlace.alone;
    final entries = [
      for (var at = row!.childAfter(dots); at != null; at = row!.childAfter(at))
        at,
    ];
    if (!shows(entries.first)) return null;
    final wide = BoxConstraints(
      maxWidth: (row! as RenderBox).constraints.maxWidth,
    );
    return entries
        .where((entry) => !shows(entry))
        .fold<double>(
          kMinInteractiveDimension,
          (high, entry) => high + entry.getDryLayout(wide).height,
        );
  }

  /// Whether its texts have been laid out anew since it was last looked at.
  bool laid = false;

  /// Where the words are, and the two ends of them.
  final LayerLink words = LayerLink();
  final LayerLink first = LayerLink();
  final LayerLink last = LayerLink();

  // The texts of the region as far as they are known, those of them that are
  // seen, and all that stood in it when it was made, with what was still to
  // come then.
  List<Selectable> _known;
  late List<Selectable> _texts;
  List<_Said> _all;

  /// Whether more texts of the same words may still come.
  late bool waits = region._isLate;

  /// Whether the region says what it said when it was made.
  bool get saysSame => _isSame(region._all, _all);

  // Of a block that comes in turn, the one that is short of its end has to say
  // what the other one begins with.
  static bool _isSame(List<_Said> one, List<_Said> other) {
    if (one.length != other.length) return false;
    for (final (i, a) in one.indexed) {
      final b = other[i];
      final (short, long) = a.words.length < b.words.length ? (a, b) : (b, a);
      final all = short.words.length;
      if (all < long.words.length && !short.more) return false;
      if (!listEquals(short.words, long.words.sublist(0, all))) return false;
    }
    return true;
  }

  // Whether all there is is marked, what is still to come with it.
  bool _isAll = false;

  /// Whether something may still come that belongs in the mark.
  bool get isShort =>
      (_isAll || _firstAt != _lastAt || _firstAt < 0) && region._isLate;

  // The texts the ends are in with the places there, the first one's sign
  // behind it and the last one's before it.
  int _firstAt = -1;
  int _lastAt = -1;
  int _from = 0;
  int _to = 0;
  RenderParagraph? _firstIn;
  RenderParagraph? _lastIn;

  // Where these two texts are on the page, whatever is known of the others.
  _Place _firstPlace = _nowhere;
  _Place _lastPlace = _nowhere;
  static const _Place _nowhere = (block: -1, paragraph: -1, part: 0);

  static T? _in<T>(List<T> all, int at) =>
      at >= 0 && at < all.length ? all[at] : null;

  static RenderParagraph? _paragraphAt(List<_Block> all, _Place place) =>
      switch (_in(all, place.block)) {
        null => null,
        final block => _in(block.texts, place.paragraph),
      };

  _Place _placeIn(List<_Block> all, Selectable text) {
    for (final (i, block) in all.indexed) {
      for (final (j, paragraph) in block.texts.indexed) {
        if (!paragraph.selectableBelongsToParagraph(text)) continue;
        final parts = _texts.where(paragraph.selectableBelongsToParagraph);
        return (block: i, paragraph: j, part: parts.toList().indexOf(text));
      }
    }
    return _nowhere;
  }

  // Which of the texts is at [place]; -1 for one that is not known yet.
  int _textAt(List<_Block> all, _Place place) {
    final paragraph = _paragraphAt(all, place);
    if (paragraph == null) return -1;
    final parts = [
      for (final (i, text) in _texts.indexed)
        if (paragraph.selectableBelongsToParagraph(text)) i,
    ];
    return place.part < parts.length ? parts[place.part] : -1;
  }

  // The end that stands still while the other one is dragged: the text it is
  // in, and which of the two places there it is. No text while nobody drags.
  int _still = -1;
  bool _stillIsEnd = false;

  /// Lets go of the end in hand.
  void letGo() => _still = -1;

  /// Whether the texts of both ends are still the ones that were marked.
  bool get isWhole =>
      _firstAt >= 0 &&
      _firstAt < _texts.length &&
      _lastAt < _texts.length &&
      (_firstIn?.selectableBelongsToParagraph(_texts[_firstAt]) ?? false) &&
      (_lastIn?.selectableBelongsToParagraph(_texts[_lastAt]) ?? false);

  static bool _isMarked(Selectable text) => switch (text.getSelection()) {
    null => false,
    final range => range.startOffset != range.endOffset,
  };

  static void _mark(Selectable text) =>
      text.dispatchSelectionEvent(const SelectAllSelectionEvent());

  static void _unmark(Selectable text) =>
      text.dispatchSelectionEvent(const ClearSelectionEvent());

  // Puts one end of [text] to a place on the screen.
  static void _put(
    Selectable text,
    Offset to, {
    required bool isEnd,
    TextGranularity by = TextGranularity.character,
  }) => text.dispatchSelectionEvent(
    isEnd
        ? SelectionEdgeUpdateEvent.forEnd(globalPosition: to, granularity: by)
        : SelectionEdgeUpdateEvent.forStart(
            globalPosition: to,
            granularity: by,
          ),
  );

  /// Marks the word at [place] in [text].
  void word(RenderParagraph text, Offset place) {
    _isAll = false;
    _texts
        .where(text.selectableBelongsToParagraph)
        .forEach(
          (one) => one.dispatchSelectionEvent(
            SelectWordSelectionEvent(globalPosition: place),
          ),
        );
    _settle();
  }

  /// Marks all there is, and what is still to come.
  void all() {
    _isAll = true;
    waits = region._isLate;
    _texts.forEach(_mark);
    _settle();
  }

  /// Begins at [place] with nothing marked yet.
  void begin(Offset place) {
    final (:at, :to, end: _) = _nearest(place);
    _still = at;
    _stillIsEnd = false;
    _put(_texts[at], to, isEnd: false);
    _put(_texts[at], to, isEnd: true);
    _keepOne(_texts[at]);
    _settle();
  }

  /// Lets go of what is marked.
  void clear() {
    // The others went with the words they held.
    for (final text in region._words.texts) {
      text.pushHandleLayers(null, null);
      if (text.getSelection() != null) _unmark(text);
    }
  }

  /// Takes the first end or the last one in hand: the other one stands still.
  void grab({required bool first}) {
    _isAll = false;
    _still = first ? _lastAt : _firstAt;
    final range = _texts[_still].getSelection()!;
    _stillIsEnd = first == (range.endOffset >= range.startOffset);
  }

  /// Takes the end in hand to [place]; whether all there is that way is marked.
  bool moveTo(Offset place, {TextGranularity by = TextGranularity.character}) {
    final (:at, :to, :end) = _nearest(place);
    final still = _still;
    final back = at < still;
    for (final (i, text) in _texts.indexed) {
      if (i < math.min(at, still) || i > math.max(at, still)) {
        if (text.getSelection() != null) _unmark(text);
      } else if (i != still) {
        _mark(text);
      }
    }
    final own = _texts[still];
    if (at != still) {
      _extend(own, forward: !back, by: TextGranularity.document);
      if (end == 0) _put(_texts[at], to, isEnd: !back, by: by);
    } else if (end != 0) {
      _extend(own, forward: end > 0, by: TextGranularity.document);
    } else {
      _put(own, to, isEnd: !_stillIsEnd, by: by);
    }
    if (!_texts.any(_isMarked)) _keepOne(own);
    _settle();
    return end != 0;
  }

  // Takes the end in hand on in the text of the still one.
  void _extend(
    Selectable own, {
    required bool forward,
    required TextGranularity by,
  }) => own.dispatchSelectionEvent(
    GranularlyExtendSelectionEvent(
      forward: forward,
      isEnd: !_stillIsEnd,
      granularity: by,
    ),
  );

  /// Takes the end of the word that was pressed at [from] on to [place], word
  /// by word. That word stays in the mark, whichever way the finger goes.
  bool stretch(RenderParagraph text, Offset from, Offset place) {
    final (:at, to: _, :end) = _nearest(place);
    final own = _texts.indexWhere(text.selectableBelongsToParagraph);
    // The text under the finger is another one by now.
    if (own < 0) return true;
    _unmark(_texts[own]);
    word(text, from);
    _still = own;
    _stillIsEnd = at < own || at == own && end < 0;
    return moveTo(place, by: TextGranularity.word);
  }

  // The two ends never meet: the one in hand keeps a sign from the other.
  void _keepOne(Selectable own) {
    for (final forward in [!_stillIsEnd, _stillIsEnd]) {
      _extend(own, forward: forward, by: TextGranularity.character);
      if (_isMarked(own)) return;
    }
  }

  // The text at [place], or the nearest one, and the place in it. [end] is 1
  // under the last of them and -1 over the first.
  ({int at, Offset to, int end}) _nearest(Offset place) {
    final box = region._box;
    final from = box.globalToLocal(place);
    Rect of(Selectable text) =>
        text.boundingBoxes.reduce((all, one) => all.expandToInclude(one));
    final rects = [
      for (final text in _texts)
        MatrixUtils.transformRect(text.getTransformTo(box), of(text)),
    ];
    final top = rects.fold(double.infinity, (at, r) => math.min(at, r.top));
    final low = rects.fold<double>(0, (at, r) => math.max(at, r.bottom));
    if (from.dy < top) return (at: 0, to: place, end: -1);
    if (from.dy >= low) return (at: rects.length - 1, to: place, end: 1);
    final seen = region._paragraphAt(place);
    var at = seen == null
        ? -1
        : _texts.indexWhere(seen.selectableBelongsToParagraph);
    if (at < 0) {
      // Beside a text counts for less than over or under it.
      double off(Rect r) {
        final up = math.max(r.top - from.dy, from.dy - r.bottom);
        final aside = math.max(r.left - from.dx, from.dx - r.right);
        return math.max<double>(0, up) * 1e4 + math.max<double>(0, aside);
      }

      at = 0;
      for (var i = 1; i < rects.length; i++) {
        if (off(rects[i]) < off(rects[at])) at = i;
      }
    }
    // Beside a line is on that line. The text itself takes a place beside it
    // for its own beginning or end.
    final way = _texts[at].getTransformTo(null);
    final back = Matrix4.tryInvert(way);
    if (back == null) return (at: at, to: place, end: 0);
    final Rect(:left, top: over, :right, :bottom) = of(_texts[at]);
    final Offset(:dx, :dy) = MatrixUtils.transformPoint(back, place);
    double inside(double at, double low, double high) =>
        at.clamp(low, math.max(low, high - _hair));
    final held = Offset(inside(dx, left, right), inside(dy, over, bottom));
    return (at: at, to: MatrixUtils.transformPoint(way, held), end: 0);
  }

  static const double _hair = 0.01;

  // Finds the two ends, and tells their texts to say where they are.
  void _settle() {
    final marked = [
      for (final (i, text) in _texts.indexed)
        if (_isMarked(text)) i,
    ];
    if (marked.isEmpty) return;
    _firstAt = marked.first;
    _lastAt = marked.last;
    final (one, other) = (_texts[_firstAt], _texts[_lastAt]);
    int low(SelectedContentRange r) => math.min(r.startOffset, r.endOffset);
    int high(SelectedContentRange r) => math.max(r.startOffset, r.endOffset);
    _from = low(one.getSelection()!);
    _to = high(other.getSelection()!);
    final all = region._blocks;
    _firstPlace = _placeIn(all, one);
    _lastPlace = _placeIn(all, other);
    _firstIn = _paragraphAt(all, _firstPlace);
    _lastIn = _paragraphAt(all, _lastPlace);
    final (oneTo, otherFrom) = (
      high(one.getSelection()!),
      low(other.getSelection()!),
    );
    _lean(one, _firstIn, _from, oneTo, isEnd: _isTurned(one));
    _lean(other, _lastIn, _to, otherFrom, isEnd: !_isTurned(other));
    for (final (i, text) in _texts.indexed) {
      if (i != _firstAt && i != _lastAt) text.pushHandleLayers(null, null);
    }
    if (_firstAt == _lastAt) {
      final turned = _isTurned(one);
      one.pushHandleLayers(turned ? last : first, turned ? first : last);
    } else {
      final (a, b) = (_isTurned(one), _isTurned(other));
      one.pushHandleLayers(a ? null : first, a ? first : null);
      other.pushHandleLayers(b ? last : null, b ? null : last);
    }
  }

  static bool _isTurned(Selectable text) {
    final range = text.getSelection()!;
    return range.startOffset > range.endOffset;
  }

  /// The first end or the last one, in the places of its text.
  SelectionPoint? pointOf({required bool first}) {
    if (!isWhole) return null;
    final text = _texts[first ? _firstAt : _lastAt];
    return _isTurned(text) == first
        ? text.value.endSelectionPoint
        : text.value.startSelectionPoint;
  }

  /// Whether the words go on to the right of that end, whichever way the text
  /// round them is read.
  bool goesRight({required bool first}) {
    final sign = first
        ? TextSelection(baseOffset: _from, extentOffset: _from + 1)
        : TextSelection(baseOffset: _to - 1, extentOffset: _to);
    final box = (first ? _firstIn : _lastIn)
        ?.getBoxesForSelection(sign)
        .firstOrNull;
    return first == (box?.direction != TextDirection.rtl);
  }

  /// Where that is in [box]; null where the row lies nowhere.
  Offset? placeOf(RenderBox box, {required bool first}) {
    final point = pointOf(first: first);
    final text = first ? _firstIn : _lastIn;
    if (point == null || text == null) return null;
    final way = text.getTransformTo(box);
    if (way.determinant() == 0) return null;
    return MatrixUtils.transformPoint(way, point.localPosition);
  }

  /// Whether that end is in sight in its row: long lines and wide tables
  /// scroll sideways, a long log up and down.
  bool inSight({required bool first}) {
    final point = pointOf(first: first);
    RenderObject? child = first ? _firstIn : _lastIn;
    if (point == null || child == null) return false;
    var at = point.localPosition;
    final box = region._box;
    while (child != null && !identical(child, box)) {
      final up = child.parent;
      if (up == null) return false;
      final way = Matrix4.identity();
      up.applyPaintTransform(child, way);
      at = MatrixUtils.transformPoint(way, at);
      final clip = up.describeApproximatePaintClip(child);
      if (clip != null && !clip.inflate(2).contains(at)) return false;
      child = up;
    }
    return true;
  }

  /// Whether the words are still those that were marked. The texts of the same
  /// words may be others by now, or lie elsewhere, and are marked again then.
  bool holds() {
    final box = region._box as _RenderRegion;
    if (!box.isStill) {
      final known = region._words.texts;
      final now = region._seenOf(known);
      final same = listEquals(known, _known) && listEquals(now, _texts);
      if (!same && !_goesOnIn(known, now)) return false;
      box.looked(known.length);
    }
    final isThere = _firstAt >= 0 && _lastAt >= 0;
    if (laid && _still < 0 && isThere) _markAgain();
    return isThere || waits;
  }

  // Takes the texts as they are [now], of all that are [known]. More or fewer
  // of them are no other words: those are told by what the page says alone.
  bool _goesOnIn(List<Selectable> known, List<Selectable> now) {
    // A row that is kept far from sight lies nowhere and is not laid out:
    // Flutter can take no text in there.
    if (region._box.getTransformTo(null).determinant() == 0) return false;
    final says = region._all;
    if (!_isSame(says, _all)) return false;
    _all = [
      for (final (i, said) in says.indexed)
        if (said.words.length < _all[i].words.length) _all[i] else said,
    ];
    final still = _in(_texts, _still);
    final (first, last) = (_in(_texts, _firstAt), _in(_texts, _lastAt));
    _known = known;
    _texts = now;
    // One that is not to be seen any more is in no copy.
    final seen = now.toSet();
    for (final text in known) {
      if (!seen.contains(text) && text.getSelection() != null) _unmark(text);
    }
    waits = region._isLate;
    laid = true;
    final all = region._blocks;
    _firstAt = _textAt(all, _firstPlace);
    _lastAt = _textAt(all, _lastPlace);
    // Nothing is marked in another text yet.
    if (!identical(first, _in(now, _firstAt)) ||
        !identical(last, _in(now, _lastAt))) {
      _firstIn = _lastIn = null;
    }
    if (still == null) return true;
    _still = now.indexOf(still);
    return _still >= 0;
  }

  // A text tells where its ends are only once one of them has moved, and takes
  // places alone: the ends go well inside the signs they stood at.
  void _markAgain() {
    laid = false;
    // It leads the bar only while both ends are known.
    if (!isWhole) region._box.markNeedsPaint();
    if (_isAll) return all();
    final (from, to) = (_from, _to);
    for (final text in _texts.getRange(_firstAt, _lastAt + 1)) {
      _unmark(text);
      _mark(text);
    }
    void put(Selectable text, int offset, {required bool isEnd}) {
      final SelectedContentRange(:startOffset, :endOffset) = text
          .getSelection()!;
      if (offset == (isEnd ? endOffset : startOffset)) return;
      final paragraph = region._paragraphOf(text)!;
      final sign = _signAt(paragraph, offset, isEnd ? startOffset : endOffset);
      if (sign == null) return;
      _put(text, paragraph.localToGlobal(sign), isEnd: isEnd);
    }

    put(_texts[_firstAt], from, isEnd: false);
    put(_texts[_lastAt], to, isEnd: true);
    _settle();
  }

  // A place well inside the first sign from [at] toward [to], on its near side;
  // null where there is none to see.
  static Offset? _signAt(RenderParagraph text, int at, int to) {
    final step = at < to ? 1 : -1;
    for (var from = at; from != to; from += step) {
      final box = text
          .getBoxesForSelection(
            TextSelection(baseOffset: from, extentOffset: from + step),
          )
          .firstOrNull;
      if (box == null || box.right - box.left < 0.5) continue;
      final atRight = (box.direction == TextDirection.ltr) == (step < 0);
      final x = lerpDouble(box.left, box.right, atRight ? 0.8 : 0.2)!;
      return Offset(x, (box.top + box.bottom) / 2);
    }
    return null;
  }

  // Between two signs, a text draws an end at either of them, and at the end of
  // a line, or of words that run the other way, those lie apart. An end belongs
  // to the sign in the mark.
  void _lean(
    Selectable text,
    RenderParagraph? paragraph,
    int at,
    int to, {
    required bool isEnd,
  }) {
    if (paragraph == null) return;
    final sign = _signAt(paragraph, at, to);
    if (sign == null || paragraph.getPositionForOffset(sign).offset != at) {
      return;
    }
    _put(text, paragraph.localToGlobal(sign), isEnd: isEnd);
  }

  void dispose() {
    seen.dispose();
    bar.dispose();
  }
}

/// A finger that rests on words, or a mouse on them.
class _Press {
  _Press(this.region, this.text, this.event) : landed = event.position;

  final _CloudyMarkableState region;

  /// The text it landed on. Code that scrolls sideways hides what is in it
  /// from any later look for as long as the finger is down.
  final RenderParagraph text;

  /// Where it is now.
  PointerEvent event;
  final Offset landed;
  Timer? rests;

  /// Where in the region the word is that it has marked; null before.
  Offset? from;

  /// Whether the mark goes along with it.
  bool goes = false;

  /// Whether it means no word: it has moved on, or was taken away.
  bool gone = false;
}

/// The mark in a chat: there is one, whatever is marked. Internal.
class CloudyMarks extends ChangeNotifier {
  /// Constructs it. `rows` are the ids of the chat's rows, `chat` is the box
  /// they are in, and `position` how that scrolls.
  CloudyMarks({
    required this._vsync,
    required this._rows,
    required this._chat,
    required this._position,
  });

  final TickerProvider _vsync;
  final Iterable<Object> Function() _rows;
  final RenderBox? Function() _chat;
  final CloudyChatPosition Function() _position;

  _Mark? _now;

  // Those on their way out.
  final List<_Mark> _going = [];

  // The other selections in the chat: code and commands that stand by
  // themselves.
  final Set<_CloudySelectsAloneState> _alone = {};

  _Press? _press;
  bool _over = false;

  @override
  void dispose() {
    _over = true;
    _press?.rests?.cancel();
    _soon?.cancel();
    _along?.dispose();
    _heard?.removeListener(_scrolls);
    for (final mark in [..._going, ?_now]) {
      mark.dispose();
    }
    super.dispose();
  }

  // -- the finger that marks --------------------------------------------------

  void _hear(_CloudyMarkableState region, PointerEvent event) {
    final press = _press;
    if (event is PointerDownEvent) {
      if (press != null || _hold != null || event.buttons != kPrimaryButton) {
        return;
      }
      final text = region._paragraphAt(event.position);
      if (text == null) return;
      // Half a second before there can be a bar.
      if (_apps == null) unawaited(_askForApps());
      final landed = _press = _Press(region, text, event);
      if (event.kind == PointerDeviceKind.mouse) return;
      landed.rests = Timer(kLongPressTimeout, _rests);
      return;
    }
    if (press == null || event.pointer != press.event.pointer) return;
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      press.gone = event is PointerCancelEvent;
      _lift();
    } else if (event is PointerMoveEvent) {
      press.event = event;
      _moves(press);
    }
  }

  void _lift() {
    _press?.rests?.cancel();
    _press = null;
    _letGo();
  }

  // So far a finger may waver and still rest.
  double _slopOf(_CloudyMarkableState region) =>
      MediaQuery.maybeGestureSettingsOf(region.context)?.touchSlop ??
      kTouchSlop;

  void _moves(_Press press) {
    final far = (press.event.position - press.landed).distance;
    if (press.goes) {
      _hold?.finger = press.event.position;
      return _follow();
    }
    if (press.from != null) {
      if (far <= _slopOf(press.region)) return;
      press.goes = true;
      _hold = _Hold(press.event.position, press: press, edge: _edgeAt(press));
      return _follow();
    }
    if (press.event.kind != PointerDeviceKind.mouse) {
      if (far <= _slopOf(press.region)) return;
      press.gone = true;
      return _lift();
    }
    if (far <= kPrecisePointerPanSlop) return;
    if (!_takes(press)) return _lift();
    // Its next move finds a text that is not known yet.
    if (!press.region._knows(press.text)) {
      return unawaited(_arrive(press.region, press.text));
    }
    _takeFrom(press.event);
    press.goes = true;
    _make(press.region, (mark) => mark.begin(press.landed));
    _hold = _Hold(press.event.position, edge: _edgeAt(press));
    _follow();
  }

  // A word may be marked right at the edge of the chat: only a finger that goes
  // on toward it from there takes the chat along.
  double _edgeAt(_Press press) {
    final chat = _chat()!;
    final at = chat.globalToLocal(press.landed).dy;
    return math.min(at, chat.size.height - at).clamp(0, _edge);
  }

  static bool _takes(_Press press) =>
      press.region.mounted &&
      press.text.attached &&
      press.text.registrar != null &&
      !(press.region.widget.writes?.call() ?? false);

  void _rests() {
    final press = _press;
    if (press == null) return;
    if (!_hasWord(press)) return _lift();
    _takeFrom(press.event);
    final _Press(:region, :text) = press;
    if (region._knows(text)) return _markWord(press);
    // The finger has rested its time, and may lift before the text comes.
    unawaited(
      _arrive(region, text).then((_) {
        final other = _press != null && !identical(press, _press);
        if (_over || press.gone || other) return;
        if (_hasWord(press) && region._knows(text)) return _markWord(press);
        if (_press != null) _lift();
      }),
    );
  }

  static bool _hasWord(_Press press) =>
      _takes(press) &&
      _CloudyMarkableState._hasWord(press.text, press.event.position);

  void _markWord(_Press press) {
    final _Press(:region, :text, :event) = press;
    press.from = region._box.globalToLocal(event.position);
    _make(region, (mark) => mark.word(text, event.position));
    cloudySelectionTick(region.context);
  }

  // Waits for [text], or for all of [region]. Texts come in with the pictures
  // alone, and nobody else may draw one now. A text that nothing hears of never
  // comes: it stops where no other one does.
  static const int _patience = 4;
  Future<void> _arrive(
    _CloudyMarkableState region, [
    RenderParagraph? text,
  ]) async {
    var had = -1;
    var idle = 0;
    bool waits() => text == null ? region._isLate : !region._knows(text);
    while (!_over && region.mounted && idle < _patience && waits()) {
      await SchedulerBinding.instance.endOfFrame;
      if (!region.mounted) return;
      final now = region._texts.length;
      idle = now == had ? idle + 1 : 0;
      had = now;
    }
  }

  // Whoever else follows the finger of [event] hears that it has left: the link
  // or the button under it, the row, the page, the list. It is gone for them
  // alone, and what listens to the finger itself still has it.
  static void _takeFrom(PointerEvent event) =>
      GestureBinding.instance.pointerRouter.route(
        PointerCancelEvent(
          viewId: event.viewId,
          timeStamp: event.timeStamp,
          pointer: event.pointer,
          kind: event.kind,
          device: event.device,
          position: event.position,
        ),
      );

  // -- the mark ---------------------------------------------------------------

  void _make(_CloudyMarkableState region, void Function(_Mark mark) how) {
    clear();
    // Two marks cannot stand in the same texts.
    if (region._mark case final old?) _drop(old);
    for (final other in _alone) {
      other._clear();
    }
    _tap = null;
    final mark = _now = _Mark(region, _vsync);
    how(mark);
    region._take(mark);
    mark.seen.go(region.context, 1, moves: false);
    _watch();
    notifyListeners();
  }

  /// Takes the mark away.
  void clear() {
    final mark = _now;
    if (mark == null) return;
    _now = null;
    _hold = null;
    _rest();
    _soon?.cancel();
    _soon = null;
    mark.stands = false;
    final region = mark.region;
    if (!region.mounted) return _drop(mark);
    _going.add(mark);
    region._take(mark);
    void look() {
      if (mark.seen.moving || mark.bar.moving) return;
      if (mark.seen.value > 0 || mark.bar.value > 0) return;
      // Not from under the clock that has just told of it.
      scheduleMicrotask(() {
        if (!_over && _going.contains(mark)) _drop(mark);
      });
    }

    mark
      ..seen.addListener(look)
      ..bar.addListener(look)
      ..seen.go(region.context, 0, moves: false)
      ..bar.go(region.context, 0, moves: false);
    look();
    notifyListeners();
  }

  // Lets go of [mark] at once.
  void _drop(_Mark mark) {
    if (identical(mark, _now)) {
      _now = null;
      _hold = null;
      _rest();
    }
    _going.remove(mark);
    mark.stands = false;
    final region = mark.region;
    // One that leaves takes its texts with it.
    if (region.mounted && identical(region._mark, mark)) {
      mark.clear();
      region._take(null);
    }
    mark.dispose();
    cloudyOutOfBuild(() {
      if (!_over) notifyListeners();
    });
  }

  // [region] leaves the chat.
  void _leave(_CloudyMarkableState region) {
    if (identical(_press?.region, region)) _lift();
    final mark = region._mark;
    if (mark == null || _over) return;
    region._mark = null;
    _drop(mark);
  }

  // Whether the app may have taken rows away since the last look. One that is
  // gone is still drawn while it fades out.
  bool _moved = false;

  /// The rows of the chat are others, or stand in another order.
  void rowsChanged() => _moved = _now != null;

  bool _has(_CloudyMarkableState region) =>
      _rows().contains(cloudyChatRowIdOf(cloudyChatRowOf(region.context)));

  // -- what the bar does ------------------------------------------------------

  static final ProcessTextService _others = DefaultProcessTextService();

  // What the phone's other apps offer for a text; null before it was asked.
  List<ProcessTextAction>? _apps;

  Future<void> _askForApps() async {
    _apps = const [];
    final apps = await _others.queryTextActions();
    if (_over || apps.isEmpty) return;
    _apps = apps;
    notifyListeners();
  }

  // As a region of Flutter's makes them.
  List<ContextMenuButtonItem> get _entries => [
    ...SelectableRegion.getSelectableButtonItems(
      selectionGeometry: const SelectionGeometry(
        status: SelectionStatus.uncollapsed,
        hasContent: true,
      ),
      onCopy: () =>
          _give((words) => Clipboard.setData(ClipboardData(text: words))),
      onSelectAll: _markAll,
      onShare: () => _give(
        (words) => SystemChannels.platform.invokeMethod('Share.invoke', words),
      ),
    ),
    for (final app in _apps ?? const <ProcessTextAction>[])
      ContextMenuButtonItem(
        label: app.label,
        onPressed: () => unawaited(_handTo(app)),
      ),
  ];

  // What is marked, as it is read; null where the words are others by now.
  String? get _marked {
    final mark = _now;
    if (mark == null || !mark.holds() || !mark.saysSame) return null;
    final words = mark.region._words.getSelectedContent()?.plainText ?? '';
    return words.isEmpty ? null : words;
  }

  bool get _isShort => _now?.isShort ?? false;

  // Waits for what is still to come; whether it is still that mark then.
  Future<bool> _isFull() async {
    final mark = _now;
    if (mark != null) await _arrive(mark.region);
    return !_over && mark != null && identical(mark, _now);
  }

  // Gives the marked words away, and the mark goes.
  Future<void> _give(Future<void> Function(String words) to) async {
    if (_isShort && !await _isFull()) return;
    if (_marked case final words?) unawaited(to(words));
    clear();
  }

  // The other app is in front until it is done. By then there may be no mark,
  // or another one.
  Future<void> _handTo(ProcessTextAction app) async {
    if (_isShort && !await _isFull()) return;
    final mark = _now;
    final words = _marked;
    if (mark == null || words == null) return clear();
    await _others.processTextAction(app.id, words, true);
    if (_over || !identical(mark, _now)) return;
    mark.handed = true;
    _look();
    notifyListeners();
  }

  void _markAll() {
    final mark = _now;
    if (mark == null || !mark.holds() || !mark.saysSame) return clear();
    mark.all();
    notifyListeners();
    _look();
  }

  // -- a tap in the chat ------------------------------------------------------

  // The finger that may be tapping while a mark stands.
  PointerDownEvent? _tap;

  // A finger lands on the rows or beside them.
  void _land(PointerDownEvent event) {
    if (_now == null) return;
    final position = _position();
    final flies = position.isScrollingNotifier.value && position.goal == null;
    // One that stops the chat on its way does no more than that.
    _tap = flies || _tap != null ? null : event;
    if (_tap != null) cloudyTakenPointer = event.pointer;
  }

  void _move(PointerMoveEvent event) {
    final tap = _tap;
    if (tap == null || tap.pointer != event.pointer) return;
    final region = _now?.region;
    if (region == null || !region.mounted) return;
    if ((event.position - tap.position).distance > _slopOf(region)) _tap = null;
  }

  // A tap takes the mark away, and nothing else hears of it.
  void _leaves(PointerEvent event) {
    if (cloudyTakenPointer == event.pointer) cloudyTakenPointer = null;
    final tap = _tap;
    if (tap == null || tap.pointer != event.pointer) return;
    _tap = null;
    if (event is! PointerUpEvent || _now == null) return;
    _takeFrom(event);
    clear();
  }

  // -- the ends ---------------------------------------------------------------

  _Hold? _hold;

  void _grab(PointerDownEvent event, {required bool first}) {
    final mark = _now;
    final chat = _chat();
    if (mark == null || chat == null || _hold != null || !mark.holds()) return;
    final end = mark.placeOf(chat, first: first);
    final point = mark.pointOf(first: first);
    if (end == null || point == null) return;
    mark.grab(first: first);
    final middle = chat.localToGlobal(end - Offset(0, point.lineHeight / 2));
    _hold = _Hold(event.position, off: middle - event.position);
    _tap = event;
    _look();
  }

  // A finger on an end moves by less than this without meaning it.
  static const double _wavers = 4;

  void _drag(PointerEvent event) {
    if (_tap case final tap?) {
      if ((event.position - tap.position).distance < _wavers) return;
      _tap = null;
    }
    _hold?.finger = event.position;
    _follow();
  }

  // Under an end lie words and buttons: a short tap on it is one on the chat.
  void _putDown(PointerEvent event) {
    _letGo();
    final tap = _tap;
    if (tap == null) return;
    final rested = event.timeStamp - tap.timeStamp >= kLongPressTimeout;
    rested ? _tap = null : _leaves(event);
  }

  void _letGo() {
    _hold = null;
    _now?.letGo();
    _rest();
    _look();
  }

  // So near the edge of the chat, or beyond it, an end takes the chat along.
  static const double _edge = 48;
  // The same for code and tables that scroll sideways.
  static const double _side = 32;

  // How fast, in px a second: where that begins, for each px further out, and
  // at most.
  static const double _slowest = 60;
  static const double _faster = 11;
  static const double _fastest = 1800;

  static double _speedAt(double deep) =>
      deep <= 0 ? 0 : math.min(_fastest, _slowest + _faster * deep);

  // Marks as far as the finger is, on the words as they lie on the screen.
  void _follow() {
    final (mark, hold, chat) = (_now, _hold, _chat());
    if (mark == null || hold == null || chat == null) return;
    if (!mark.holds()) return _drop(mark);
    final at = chat.globalToLocal(hold.finger);
    final deep = math.max(_edge - at.dy, at.dy - chat.size.height + _edge);
    // At the edge the end is at the finger itself, or the last line there could
    // not be left behind.
    final off = hold.off * (1 - (deep / _edge).clamp(0.0, 1.0));
    final place = chat.globalToLocal(hold.finger + off);
    final to = chat.localToGlobal(
      Offset(place.dx, place.dy.clamp(0.0, chat.size.height)),
    );
    hold.done = switch (hold.press) {
      final press? => mark.stretch(
        press.text,
        mark.region._box.localToGlobal(press.from!),
        to,
      ),
      null => mark.moveTo(to),
    };
    notifyListeners();
    _look();
    if (_speed != 0 || _sideways().isNotEmpty) _run();
  }

  // How fast the chat goes now, down as a positive number.
  double get _speed {
    final (hold, chat) = (_hold, _chat());
    if (hold == null || chat == null || hold.done) return 0;
    final at = chat.globalToLocal(hold.finger).dy;
    final down = _speedAt(at - chat.size.height + hold.edge);
    final speed = down > 0 ? down : -_speedAt(hold.edge - at);
    final position = _position();
    if (speed > 0 && position.pixels <= position.minScrollExtent + 0.5 ||
        speed < 0 && position.pixels >= position.maxScrollExtent - 0.5) {
      return 0;
    }
    return speed;
  }

  // What scrolls sideways under the finger, and how fast it goes.
  List<(ScrollPosition, double)> _sideways() {
    final (mark, hold) = (_now, _hold);
    if (mark == null || hold == null || hold.press != null) return const [];
    final at = hold.finger + hold.off;
    final found = <(ScrollPosition, double)>[];
    for (final scroller in hold.scrollers ??= _scrollersIn(mark.region)) {
      if (!scroller.mounted) continue;
      final box = scroller.context.findRenderObject()! as RenderBox;
      final place = box.globalToLocal(at);
      if (place.dy < 0 || place.dy >= box.size.height) continue;
      final right = _speedAt(place.dx - box.size.width + _side);
      final speed = right > 0 ? right : -_speedAt(_side - place.dx);
      final position = scroller.position;
      final by = scroller.axisDirection == AxisDirection.left ? -speed : speed;
      if (by > 0 && position.pixels < position.maxScrollExtent ||
          by < 0 && position.pixels > position.minScrollExtent) {
        found.add((position, by));
      }
    }
    return found;
  }

  static List<ScrollableState> _scrollersIn(_CloudyMarkableState region) {
    final found = <ScrollableState>[];
    void look(Element at) {
      if (at case StatefulElement(:final ScrollableState state)
          when axisDirectionToAxis(state.axisDirection) == Axis.horizontal) {
        found.add(state);
      }
      at.visitChildElements(look);
    }

    region.context.visitChildElements(look);
    return found;
  }

  Ticker? _along;
  Duration _last = Duration.zero;

  void _run() {
    final along = _along ??= _vsync.createTicker(_tick);
    if (along.isActive) return;
    _last = Duration.zero;
    along.start();
  }

  void _rest() => _along?.stop();

  void _tick(Duration elapsed) {
    final seconds = math.min(
      0.05,
      (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond,
    );
    _last = elapsed;
    if (seconds <= 0) return;
    // What the last picture brought in is marked first.
    _follow();
    final speed = _speed;
    final sideways = _sideways();
    if (speed == 0 && sideways.isEmpty) return _rest();
    if (speed != 0) _go(_position(), -speed * seconds);
    for (final (position, speed) in sideways) {
      _go(position, speed * seconds);
    }
  }

  static void _go(ScrollPosition position, double by) => position.jumpTo(
    (position.pixels + by).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    ),
  );

  // -- the bar ----------------------------------------------------------------

  _BarPlace? _bar;

  // How high the bar gets, as far as is known.
  double _tall = _BarPlace.alone;

  // After a scroll the bar waits so long: the chat may go on.
  static const Duration _calm = Duration(milliseconds: 160);
  Timer? _soon;

  ValueListenable<bool>? _heard;

  void _scrolls() {
    if (_over) return;
    if (_now == null) {
      _heard?.removeListener(_scrolls);
      _heard = null;
      return;
    }
    if (!(_heard?.value ?? false)) {
      _soon?.cancel();
      _soon = Timer(_calm, () {
        _soon = null;
        _look();
      });
    }
    // In a layout nothing may build; the look after the frame does it.
    cloudyOutOfBuild(_look);
  }

  // Nothing moves without a picture, so a look after each one that is drawn
  // anyway misses nothing and asks for none.
  bool _watches = false;
  void _watch() {
    if (_watches) return;
    _watches = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _watches = false;
      if (_over || _now == null) return;
      // Texts that came in this frame are known a moment later.
      scheduleMicrotask(() => scheduleMicrotask(_look));
      _watch();
    });
  }

  bool _arrives = false;
  void _look() {
    final mark = _now;
    if (_over || mark == null) return;
    if (!mark.region.mounted || !mark.holds()) return _drop(mark);
    if (mark.waits && !_arrives) {
      _arrives = true;
      unawaited(
        _arrive(mark.region).then((_) {
          _arrives = false;
          mark.waits = false;
          _look();
        }),
      );
    }
    if (_moved) {
      _moved = false;
      if (!_has(mark.region)) return clear();
    }
    final position = _position();
    final scrolling = position.isScrollingNotifier;
    if (!identical(scrolling, _heard)) {
      _heard?.removeListener(_scrolls);
      _heard = scrolling..addListener(_scrolls);
    }
    final ends = (
      mark.bar.goal == 1 || mark.bar.value > 0,
      mark.inSight(first: true),
      mark.inSight(first: false),
      mark.pointOf(first: true)?.lineHeight,
      mark.pointOf(first: false)?.lineHeight,
    );
    var changed = ends != _ends;
    _ends = ends;
    if (Theme.of(mark.region.context).platform == TargetPlatform.android) {
      _tall = mark.tallest ?? _tall;
    }
    final place =
        mark.handed ||
            scrolling.value ||
            _soon != null ||
            _hold != null ||
            _press?.from != null
        ? null
        : _placeOver(mark);
    if (place != null && place != _bar) {
      _bar = place;
      changed = true;
    }
    final goal = place == null ? 0.0 : 1.0;
    if (mark.bar.goal != goal) {
      mark.bar.go(mark.region.context, goal, moves: false);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  // Whether the bar is there, which of the ends are in sight in their row, and
  // how high their lines are.
  (bool, bool, bool, double?, double?)? _ends;

  _BarPlace? _placeOver(_Mark mark) {
    final chat = _chat();
    if (chat == null) return null;
    final from = mark.placeOf(chat, first: true);
    final to = mark.placeOf(chat, first: false);
    final high = mark.pointOf(first: true)?.lineHeight;
    if (from == null || to == null || high == null) return null;
    final box = mark.region._box;
    final corner = box.localToGlobal(Offset.zero, ancestor: chat);
    final oneLine = (from.dy - to.dy).abs() < high / 2;
    final middle = oneLine
        ? (from.dx + to.dx) / 2
        : corner.dx + box.size.width / 2;
    _BarPlace? placeIn(Rect room, {bool floats = false}) => _BarPlace.over(
      Rect.fromLTRB(middle, from.dy - high, middle, to.dy),
      line: high,
      tall: _tall,
      chat: chat.size,
      room: room,
      words: corner,
      platform: Theme.of(mark.region.context).platform,
      floats: floats,
    );
    final inChat = placeIn(Offset.zero & chat.size);
    if (inChat == null || inChat.whole) return inChat;
    final floating = placeIn(_free(mark.region.context, chat), floats: true)!;
    final cut = _tall + 2 * _BarPlace._edge > chat.size.height;
    return floating.whole || cut ? floating : inChat;
  }

  // What is free of the screen over and under the chat and in it, measured from
  // the corner of the chat: over an open keyboard that can be lower than the
  // list of the bar.
  static Rect _free(BuildContext context, RenderBox chat) {
    final over = Overlay.of(context).context;
    final screen = over.findRenderObject()! as RenderBox;
    // The keyboard, or what lies at the edges while there is none.
    final data =
        over.getInheritedWidgetOfExactType<MediaQuery>()?.data ??
        const MediaQueryData();
    final free = (data.viewInsets + data.padding)
        .deflateRect(Offset.zero & screen.size)
        .shift(-chat.localToGlobal(Offset.zero, ancestor: screen));
    // As wide as the chat: it leaves with that when a page is slid aside.
    return Rect.fromLTRB(0, free.top, chat.size.width, free.bottom);
  }
}

/// Who holds an end, and where.
class _Hold {
  _Hold(
    this.finger, {
    this.off = Offset.zero,
    this.edge = CloudyMarks._edge,
    this.press,
  });

  Offset finger;

  /// How near the edge of the chat it takes that along.
  final double edge;

  /// From the finger to the middle of the line at the end it holds.
  final Offset off;

  /// The finger that made the mark and has not lifted since.
  final _Press? press;

  /// Whether there is nothing more to mark that way.
  bool done = false;

  /// What scrolls sideways among the words.
  List<ScrollableState>? scrollers;
}

/// Where the bar stands, in the chat, and where the words were then.
@immutable
class _BarPlace {
  const _BarPlace(
    this.above,
    this.below, {
    required this.words,
    required this.room,
    required this.floats,
    required this.whole,
  });

  /// How high the bar is while no list is open.
  static const double alone = 44;

  // What such a bar needs over the words, or under them and their ends.
  static const double _over = 72;
  static const double _under = 100;

  // It stands so much further off than by itself, clear of the finger's room
  // on the ends: Apple's first one stands over its line, and all others hang
  // under theirs.
  static const double _ball = 12;
  static const double _appleHangs = 20;
  static const double _androidHangs = 28;

  // A desktop's menu under the words.
  static const double _menuHangs = 32;

  // From an anchor to the bar under it, and to the one over it.
  static const double _toUnder =
      TextSelectionToolbar.kToolbarContentDistanceBelow;
  static const double _toOver = 8;

  // Where the bar lies in a mark that leaves no room.
  static const double _inside = 12;

  // It keeps so far from the edges of its room.
  static const double _edge = 8;

  /// Over [mark], under it, or at the top of the chat where that fills it; null
  /// where none of it is in sight. Its first line is [line] high. The bar
  /// stands in the chat and gets as high as [tall] in the [room] once its list
  /// is open: it stands where that is so, if there is such a place.
  static _BarPlace? over(
    Rect mark, {
    required double line,
    required double tall,
    required Size chat,
    required Rect room,
    required Offset words,
    required TargetPlatform platform,
    required bool floats,
  }) {
    if (mark.bottom <= 0 || mark.top >= chat.height) return null;
    final x = mark.center.dx;
    final fits = mark.bottom <= chat.height - _under;
    // A list that is higher than its room still has to be laid out.
    final high = math.max(room.height, tall + 2 * _edge);
    final all = room.topLeft & Size(room.width, high);
    _BarPlace at(double above, double below, {bool whole = true}) => _BarPlace(
      Offset(x, above),
      Offset(x, below),
      words: words,
      room: all,
      floats: floats,
      whole: whole,
    );
    switch (platform) {
      case TargetPlatform.linux ||
          TargetPlatform.macOS ||
          TargetPlatform.windows:
        // A menu there hangs from its corner.
        final hangs = fits
            ? mark.bottom + _menuHangs
            : math.max<double>(0, mark.top - _under);
        return at(hangs, hangs);
      case TargetPlatform.android ||
          TargetPlatform.fuchsia ||
          TargetPlatform.iOS:
        final apple = platform == TargetPlatform.iOS;
        final top = mark.top - (apple ? _ball : 0);
        final under = mark.bottom + (apple ? _appleHangs : _androidHangs);
        // An anchor at the very top sends the bar to the one under the words.
        final below = at(room.top, under);
        final ends = room.bottom - _edge;
        if (top >= _over && top - _toOver - tall >= room.top + _edge) {
          return at(top, top);
        }
        if (fits && under + _toUnder + tall <= ends) return below;
        // Among the words, clear of both ends: at the top of the chat, or under
        // the first end.
        final first = apple ? top : mark.top + line;
        final free = first + CloudyControls.hit;
        final last = math.min(ends, mark.bottom - line);
        for (final from in [if (top < _over) _inside, free]) {
          final meets = from < free && from + tall > first;
          if (from >= _inside && !meets && from + tall <= last) {
            return at(room.top, from - _toUnder);
          }
        }
        // The list has to lie on an end then. It opens upwards, whole.
        if (top >= _over) return at(top, top, whole: false);
        if (fits) {
          final foot = under + _toUnder + alone + _toOver;
          return at(foot, foot, whole: false);
        }
        return at(room.top, _inside - _toUnder, whole: false);
    }
  }

  final Offset above;
  final Offset below;
  final Offset words;

  /// What it may lie on.
  final Rect room;

  /// Whether that is more than the chat, so that it lies over the page.
  final bool floats;

  /// Whether all of its list is seen there and leaves both ends free.
  final bool whole;

  // The bar goes along with the words, so it is the same place wherever they
  // are.
  @override
  bool operator ==(Object other) {
    if (other is! _BarPlace) return false;
    bool same(Offset one, Offset two) =>
        (two - other.words - one + words).distance < 0.5;
    return floats == other.floats &&
        same(above, other.above) &&
        same(below, other.below) &&
        same(room.topLeft, other.room.topLeft) &&
        same(room.bottomRight, other.room.bottomRight);
  }

  @override
  int get hashCode => 0;
}

class _Rows extends SingleChildRenderObjectWidget {
  const _Rows({required this.marks, required super.child});

  final CloudyMarks? marks;

  @override
  _RenderRows createRenderObject(BuildContext context) => _RenderRows(marks);

  @override
  void updateRenderObject(BuildContext context, _RenderRows renderObject) =>
      renderObject.marks = marks;
}

/// Hears a finger before anything in the rows does while a mark stands: what it
/// lands on shows no press then, and is told that it left before it lifts.
class _RenderRows extends RenderProxyBox {
  _RenderRows(this.marks);

  CloudyMarks? marks;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final stands = marks?._now != null;
    if (stands) result.add(BoxHitTestEntry(this, position));
    return child!.hitTest(result, position: position) || stands;
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) => switch (event) {
    PointerDownEvent() => marks?._land(event),
    PointerMoveEvent() => marks?._move(event),
    PointerUpEvent() || PointerCancelEvent() => marks?._leaves(event),
    _ => null,
  };
}

/// The ends of the mark and its bar over the rows of a chat. Internal.
class CloudyMarksLayer extends StatelessWidget {
  /// Shows those of [marks] over [child].
  const CloudyMarksLayer({required this.marks, required this.child, super.key});

  /// The chat's marks; null where none are made.
  final CloudyMarks? marks;

  /// What holds the rows.
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _Rows(marks: marks, child: child),
      if (marks case final marks?)
        ListenableBuilder(
          listenable: marks,
          builder: (context, _) => ClipRect(
            child: Stack(fit: StackFit.expand, children: [..._over(marks)]),
          ),
        ),
    ],
  );

  static Iterable<Widget> _over(CloudyMarks marks) sync* {
    for (final mark in [...marks._going, ?marks._now]) {
      final bar = marks._bar;
      final shows = mark.bar.goal == 1 || mark.bar.value > 0;
      for (final (i, part) in [
        _End(marks, mark, first: true),
        _End(marks, mark, first: false),
        if (bar != null && shows) _Bar(marks, mark, bar),
      ].indexed) {
        yield Positioned(
          key: ValueKey((mark, i)),
          left: 0,
          top: 0,
          child: part,
        );
      }
    }
  }
}

/// One end of the mark, with room for a finger round it.
class _End extends StatelessWidget {
  const _End(this.marks, this.mark, {required this.first});

  final CloudyMarks marks;
  final _Mark mark;
  final bool first;

  static const double _reach = CloudyControls.hit;

  // How far a finger may land on the words' side of it.
  static const double _inward = 10;

  @override
  Widget build(BuildContext context) {
    final point = mark.pointOf(first: first);
    if (point == null) return const SizedBox.shrink();
    final lineHeight = point.lineHeight;
    final apple = Theme.of(context).platform == TargetPlatform.iOS;
    // It hangs on the side where the mark is not.
    final left = mark.goesRight(first: first);
    final handleType = left
        ? TextSelectionHandleType.left
        : TextSelectionHandleType.right;
    final Size size;
    // Where in the drawing the end of the words is.
    final Offset tip;
    final Widget drawing;
    if (apple) {
      size = Size(2 * _ApplePin.ball, lineHeight + _ApplePin.over);
      tip = Offset(_ApplePin.ball, first ? size.height : lineHeight);
      drawing = CustomPaint(
        size: size,
        painter: _ApplePin(
          TextSelectionTheme.of(context).selectionHandleColor ??
              Theme.of(context).colorScheme.primary,
          up: first,
        ),
      );
    } else {
      size = materialTextSelectionControls.getHandleSize(lineHeight);
      tip = materialTextSelectionControls.getHandleAnchor(
        handleType,
        lineHeight,
      );
      drawing = materialTextSelectionControls.buildHandle(
        context,
        handleType,
        lineHeight,
      );
    }
    // The finger reaches away from the words, where the other end is not.
    final high = math.max(_reach, size.height + _inward);
    final corner = Offset(left ? _inward - _reach : -_inward, -tip.dy);
    final at = Offset(-tip.dx - corner.dx, 0);
    return CompositedTransformFollower(
      link: first ? mark.first : mark.last,
      showWhenUnlinked: false,
      offset: corner,
      child: ExcludeSemantics(
        child: CloudyFade(
          on: mark.drawn,
          shows: () => mark.inSight(first: first) ? mark.endsSeen : 0,
          there: () =>
              mark.stands && !mark.handed && mark.inSight(first: first),
          child: _EndRoom(
            chat: marks._chat,
            drawing: at & size,
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              gestures: {
                _EndDrag: GestureRecognizerFactoryWithHandlers<_EndDrag>(
                  () => _EndDrag(debugOwner: this),
                  (drag) => drag
                    ..onDown = ((event) => marks._grab(event, first: first))
                    ..onMove = marks._drag
                    ..onEnd = marks._putDown,
                ),
              },
              child: SizedBox(
                width: _reach,
                height: high,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fromRect(rect: at & size, child: drawing),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets a finger find the end in [child] while some of its [drawing] is in the
/// chat: its room reaches further than that, and is the rows' once it is gone.
class _EndRoom extends SingleChildRenderObjectWidget {
  const _EndRoom({
    required this.chat,
    required this.drawing,
    required super.child,
  });

  final RenderBox? Function() chat;
  final Rect drawing;

  @override
  _RenderEndRoom createRenderObject(BuildContext context) =>
      _RenderEndRoom(this);

  @override
  void updateRenderObject(BuildContext context, _RenderEndRoom renderObject) =>
      renderObject._room = this;
}

class _RenderEndRoom extends RenderProxyBox {
  _RenderEndRoom(this._room);

  _EndRoom _room;

  bool get _isSeen {
    final chat = _room.chat();
    if (chat == null) return false;
    Rect placed(RenderBox box, Rect part) =>
        MatrixUtils.transformRect(box.getTransformTo(null), part);
    return placed(
      this,
      _room.drawing,
    ).overlaps(placed(chat, Offset.zero & chat.size));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _isSeen && super.hitTest(result, position: position);
}

/// Has the finger from the moment it lands: nothing under an end scrolls or is
/// swiped by it.
class _EndDrag extends OneSequenceGestureRecognizer {
  _EndDrag({super.debugOwner});

  ValueChanged<PointerDownEvent>? onDown;
  ValueChanged<PointerEvent>? onMove;
  ValueChanged<PointerEvent>? onEnd;

  int? _pointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return;
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    onDown?.call(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) onMove?.call(event);
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    stopTrackingPointer(event.pointer);
    onEnd?.call(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _pointer = null;

  @override
  String get debugDescription => 'end of a mark';
}

/// Apple's end of a selection: a ball on a line as high as the text.
class _ApplePin extends CustomPainter {
  const _ApplePin(this.color, {required this.up});

  static const double ball = 6;

  // The ball stands over the line by so much.
  static const double over = 2 * ball - 1.5;

  final Color color;

  /// Whether the ball is over the line, not under it.
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = Offset(ball, up ? ball : size.height - ball);
    canvas.drawPath(
      Path()
        ..addOval(Rect.fromCircle(center: middle, radius: ball))
        ..addRect(
          Rect.fromLTRB(
            ball - 1,
            up ? over : 0,
            ball + 1,
            up ? size.height : size.height - over,
          ),
        ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ApplePin oldDelegate) =>
      color != oldDelegate.color || up != oldDelegate.up;
}

/// What can be done with the marked words, as the platform draws it.
class _Bar extends StatefulWidget {
  const _Bar(this.marks, this.mark, this.place);

  final CloudyMarks marks;
  final _Mark mark;
  final _BarPlace place;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  // The same one for as long as nothing in it changes: one that is built anew
  // shuts the list behind its dots, and a chat builds with every word that is
  // written in it.
  late Widget _bar;
  (_BarPlace, List<ProcessTextAction>?)? _of;

  final OverlayPortalController _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) {
    final _Bar(:marks, :mark, :place) = widget;
    final _BarPlace(:above, :below, :words, :room) = place;
    if (_of != (place, marks._apps)) {
      _of = (place, marks._apps);
      _bar = CloudyTextBar(
        key: mark.barKey,
        child: AdaptiveTextSelectionToolbar.buttonItems(
          anchors: TextSelectionToolbarAnchors(
            primaryAnchor: above - room.topLeft,
            secondaryAnchor: below - room.topLeft,
          ),
          buttonItems: marks._entries,
        ),
      );
    }
    final placed = CompositedTransformFollower(
      link: mark.words,
      showWhenUnlinked: false,
      offset: room.topLeft - words,
      child: Align(
        alignment: Alignment.topLeft,
        child: CloudyFade(
          on: mark.bar,
          shows: () => mark.bar.value,
          there: () => mark.stands && mark.bar.goal == 1,
          child: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(size: room.size, padding: EdgeInsets.zero),
            child: SizedBox.fromSize(size: room.size, child: _bar),
          ),
        ),
      ),
    );
    if (!place.floats) return placed;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (_) => placed,
    );
  }
}

/// Text that is marked by itself, by Flutter's own selection. In a chat it
/// takes the mark elsewhere away, and a mark elsewhere takes this one.
/// Internal.
class CloudySelectsAlone extends StatefulWidget {
  /// Lets the text in [child] be selected.
  const CloudySelectsAlone({required this.child, super.key});

  /// What holds the text.
  final Widget child;

  @override
  State<CloudySelectsAlone> createState() => _CloudySelectsAloneState();
}

class _CloudySelectsAloneState extends State<CloudySelectsAlone> {
  final GlobalKey<SelectionAreaState> _area = GlobalKey();
  CloudyMarks? _marks;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final marks = CloudyMarksScope.maybeOf(context);
    if (identical(marks, _marks)) return;
    _marks?._alone.remove(this);
    _marks = marks?.._alone.add(this);
  }

  @override
  void dispose() {
    _marks?._alone.remove(this);
    super.dispose();
  }

  void _clear() => _area.currentState?.selectableRegion.clearSelection();

  void _changed(SelectedContent? content) {
    if (content == null || content.plainText.isEmpty) return;
    final marks = _marks;
    if (marks == null) return;
    marks.clear();
    for (final other in marks._alone) {
      if (!identical(other, this)) other._clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      key: _area,
      onSelectionChanged: _marks == null ? null : _changed,
      contextMenuBuilder: CloudyTextBar.ofArea,
      child: widget.child,
    );
  }
}
