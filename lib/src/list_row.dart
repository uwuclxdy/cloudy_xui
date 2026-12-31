// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The row of a list of things with a name: a session, a person, a mail. A
// CloudyBlockRow with its places filled, so it presses, stands in a block and
// grows into its page as every one does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/menu.dart'
    show CloudyMenuEntry, CloudyPartMenu, cloudyOpens;
import 'package:cloudy_xui/src/native_bar.dart' show cloudyShow;
import 'package:cloudy_xui/src/one_line.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/row_ask.dart';
import 'package:cloudy_xui/src/row_content.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/tap_guard.dart' show CloudyTapGuardWords;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One row of a list of things with a name.
///
/// ```dart
/// CloudyListRow(
///   id: session.id,
///   mark: CloudyStateMark(session.state),
///   title: session.name,
///   time: '2 min',
///   note: 'Running 48 tests',
///   figure: '28 tok/s',
///   meta: CloudyMetaLine(
///     owner: session.account,
///     place: session.folder,
///     fill: session.memory,
///   ).parts,
///   onPressed: () => open(session),
/// )
/// ```
///
/// It takes its tone and its corners from the `CloudyBlock` or the
/// `CloudyGlideList` it stands in, and has no ground on the bare page. With an
/// [id] a `CloudyPageRoute` grows out of it; its mark, its name and its note
/// travel into the page's head as `'mark'`, `'name'` and `'note'`, the name
/// and the note only where both say the same words.
///
/// What stands in [end] and [below] is pressed by itself: a button there never
/// presses the row, and a screen reader finds it after the row.
///
/// Given other values it changes in place: a figure turns into the next one,
/// words that differ cross over, a line that comes or goes fades and the ones
/// round it glide.
class CloudyListRow extends StatefulWidget {
  /// The row of [title].
  const CloudyListRow({
    required this.title,
    super.key,
    this.id,
    this.mark,
    this.time,
    this.note,
    this.noteStyle,
    this.noteLines = 1,
    this.figure,
    this.ask,
    this.meta = const [],
    this.end,
    this.below,
    this.onPressed,
    this.menu,
    this.panel,
    this.semanticLabel,
    this.selected,
    this.focusNode,
  }) : assert(
         ask == null || (note == null && end == null),
         'CloudyListRow: a request takes the places of the note and the end',
       ),
       assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyListRow: a press does one thing; give it onPressed, menu or '
         'panel',
       );

  /// The id of the thing, never its place in the list. See
  /// `CloudyBlockRow.id`.
  final Object? id;

  /// What stands before the name: a `CloudyStateMark`, a face, an icon. It is
  /// centred on the name's line and gives the texts their edge.
  final Widget? mark;

  /// The name, on one line.
  final String title;

  /// When something last happened to it, at the end of the name's line.
  final String? time;

  /// What it is doing or what was said last, under the name.
  final String? note;

  /// Laid over the note's own style: `CloudyType.codeLines` for a command.
  final TextStyle? noteStyle;

  /// How many lines the note may take before it ends in dots.
  final int noteLines;

  /// A figure at the end of the [note]'s line, under the time: a speed, how
  /// many are left.
  final String? figure;

  /// What it asks leave for, in the place of the [note], with its two answers
  /// in the place of the [end].
  final CloudyRowAsk? ask;

  /// The last line, as the parts of a [CloudyOneLine]. A `CloudyMetaLine` has
  /// the usual ones ready.
  final List<Widget> meta;

  /// What stands at the row's end, under the time: a pair of buttons, a count.
  final Widget? end;

  /// What stands under all of it, as wide as the texts: why an answer was
  /// refused, what else waits.
  final Widget? below;

  /// Runs on a tap on the row. With neither this nor a [menu] nor a [panel] the
  /// row is there to be read only.
  final VoidCallback? onPressed;

  /// The rows of the menu a tap on the row opens, in the place of [onPressed]:
  /// see `CloudyMenuEntry`. With one that has no row this one is there to be
  /// read only. For a row that opens a page and has a menu beside it, give a
  /// `CloudyButton` in [end] the menu.
  final List<CloudyMenuEntry>? menu;

  /// Builds what stands in the small panel a tap on the row opens, in the place
  /// of [onPressed]: see `CloudyButton.panel`.
  final WidgetBuilder? panel;

  /// What a screen reader says for the row. Null says the name, the note and
  /// the time; give one when the mark or [meta] says something too.
  final String? semanticLabel;

  /// Whether it is the picked one of the list. A screen reader says so; to show
  /// it, let the row stand on [CloudyTone.chosen].
  final bool? selected;

  /// The row's focus node.
  final FocusNode? focusNode;

  @override
  State<CloudyListRow> createState() => _CloudyListRowState();
}

typedef _On = ({CloudyTone? tone, bool nested});

class _CloudyListRowState extends State<CloudyListRow>
    with TickerProviderStateMixin {
  // The row with what it had before and has no more, until that has faded.
  late CloudyListRow _had = widget;
  Set<CloudyRowSlot> _gone = {};

  // The row whose note or request stands there, and what stands at the end.
  late CloudyListRow? _said = _sayingOf(widget);
  late Widget? _end = _endOf(widget);

  // What the end and what stands below lie on.
  _On? _endOn;
  _On? _belowOn;

  static CloudyListRow? _sayingOf(CloudyListRow row) =>
      row.note == null && row.ask == null && row.figure == null ? null : row;

  // Where what it asks is drawn.
  final CloudyTapGuardWords _asked = CloudyTapGuardWords();

  Widget? _endOf(CloudyListRow row) => switch (row.ask) {
    final ask? when ask.offers => CloudyRowAnswers(
      ask,
      asked: _asked,
      spoken: _speaks(row, ask.what),
      onEarly: _show,
    ),
    _ => row.end,
  };

  // Whether a screen reader hears all of [command] in [row]: a label of the
  // app's own may leave it out, or hold its letters only within other words.
  static bool _speaks(CloudyListRow row, String command) {
    final label = row.semanticLabel;
    if (label == null ||
        row.onPressed == null && !cloudyOpens(row.menu, row.panel)) {
      return true;
    }
    return RegExp('(?<![A-Za-z0-9_])${RegExp.escape(command)}(?![A-Za-z0-9_])')
        .hasMatch(label);
  }

  // Brings all of the row into sight, clear of the bars that lie over its list
  // and of the edges a page fades out at.
  void _show() {
    final row = context.findRenderObject();
    if (row is! RenderBox || !row.hasSize) return;
    if (_asked.inSight && !_asked.covered(View.of(context).viewId)) return;
    // The rows of a list that keeps clear of the bars are told of none.
    final list = Scrollable.maybeOf(context)?.context ?? context;
    cloudyShow(
      row,
      rect: MediaQuery.paddingOf(list)
          .inflateRect(Offset.zero & row.size)
          .inflate(CloudySpace.edge),
      duration: cloudyReduceMotion(context)
          ? Duration.zero
          : CloudyMotion.toEnd,
      curve: CloudyMotion.easeOut,
    );
  }

  @override
  void didUpdateWidget(CloudyListRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    T? keep<T>(CloudyRowSlot slot, T? had, T? now) {
      if (now != null) {
        _gone = {..._gone}..remove(slot);
      } else if (had != null) {
        _gone = {..._gone, slot};
      }
      return now ?? had;
    }

    List<Widget>? some(List<Widget> meta) => meta.isEmpty ? null : meta;
    _said = keep(CloudyRowSlot.note, _said, _sayingOf(widget));
    _end = keep(CloudyRowSlot.end, _end, _endOf(widget));
    _had = CloudyListRow(
      title: widget.title,
      time: keep(CloudyRowSlot.time, _had.time, widget.time),
      meta:
          keep(CloudyRowSlot.meta, some(_had.meta), some(widget.meta)) ??
          const [],
      below: keep(CloudyRowSlot.below, _had.below, widget.below),
    );
  }

  void _onSettled() {
    if (_gone.isEmpty) return;
    setState(() {
      _had = widget;
      _said = _sayingOf(widget);
      _end = _endOf(widget);
      _gone = {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyListRow(:id, :mark) = widget;
    final note = CloudyType.note.copyWith(color: p.text4);
    Widget travels(String tag, Widget child, {String? words}) =>
        id == null ? child : CloudyHero(tag: tag, words: words, child: child);
    Widget line(
      String words,
      TextStyle style, {
      int lines = 1,
      AlignmentDirectional keeps = AlignmentDirectional.centerStart,
    }) => CloudyWords(
      words,
      vsync: this,
      // The row glides what stands under it by itself.
      glidesHeight: false,
      keeps: keeps,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final name = CloudyType.name.copyWith(color: p.text);
    final around = DefaultTextStyle.of(context);
    // A row of three lines has more air.
    final story = _sayingOf(widget) != null && widget.meta.isNotEmpty;
    // A command stands as high as any other note, or its row would not be as
    // high as the ones round it.
    TextStyle noted(TextStyle? own) {
      final style = note.merge(own);
      return own == null
          ? style
          : style.copyWith(
              height: note.height! * note.fontSize! / style.fontSize!,
            );
    }

    // A guest is no child of the part, so it is told what it lies on.
    final slot = CloudySlot.maybeOf(context);
    final now = slot == null ? null : (tone: slot.tone, nested: slot.nested);
    // One that leaves goes in the tone it stood on.
    if (!_gone.contains(CloudyRowSlot.end)) _endOn = now;
    if (!_gone.contains(CloudyRowSlot.below)) _belowOn = now;
    Widget? guest(Widget? child, _On? on) => child == null || on == null
        ? child
        : CloudySlot.none(
            child: CloudyGround(tone: on.tone, nested: on.nested, child: child),
          );

    final more = switch (widget.ask) {
      final ask? when ask.others > 0 => ask.words.others(ask.others),
      _ => null,
    };
    final scaler = MediaQuery.textScalerOf(context);
    final noteHeight = scaler.scale(note.fontSize!) * note.height!;
    final content = CloudyRowContent(
      vsync: this,
      gone: _gone,
      still: cloudyReduceMotion(context),
      direction: Directionality.of(context),
      nameLine: scaler.scale(name.fontSize!) * name.height!,
      margin: story ? 11 : 8,
      onSettled: _onSettled,
      whole: widget.ask != null,
      parts: {
        if (mark != null) CloudyRowSlot.mark: travels('mark', mark),
        CloudyRowSlot.title: travels(
          'name',
          line(widget.title, name),
          words: widget.title,
        ),
        if (_had.time case final time?)
          CloudyRowSlot.time: line(
            time,
            note,
            keeps: AlignmentDirectional.centerEnd,
          ),
        if (_said case CloudyListRow(
          :final ask,
          note: final words,
          :final figure,
        ))
          CloudyRowSlot.note: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CloudySwap(
                  state: ask != null,
                  inTurn: true,
                  focus: false,
                  alignment: AlignmentDirectional.topStart,
                  child: switch (ask) {
                    final request? => CloudyCutSeen(
                      words: _asked,
                      child: CloudyRowAsked(request),
                    ),
                    null when words != null => travels(
                      'note',
                      line(
                        _said!.noteStyle?.fontFamily == CloudyType.monoFamily
                            ? cloudyDrawnCode(words)
                            : words,
                        noted(_said!.noteStyle),
                        lines: _said!.noteLines,
                      ),
                      words: words,
                    ),
                    null => null,
                  },
                ),
              ),
              if (ask != null)
                Padding(
                  // Centre the taller pill on line one without sizing the row.
                  padding: EdgeInsets.only(top: noteHeight.round() / 2),
                  child: Align(
                    heightFactor: 0,
                    widthFactor: 1,
                    child: CloudySwap(
                      room: CloudySwapRoom.widens,
                      alignment: AlignmentDirectional.centerEnd,
                      focus: false,
                      child: ask.others > 0
                          ? Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: CloudySpace.between,
                              ),
                              child: Semantics(
                                excludeSemantics: true,
                                label: more,
                                child: CloudyTag('+${ask.others}'),
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: figure == null ? 0 : CloudySpace.inset,
                ),
                // A figure that ticks is only written anew: moving from one
                // into the next would cost a picture in every frame, for as
                // long as anybody works.
                child: CloudySwap(
                  state: figure == null ? null : cloudyWords(figure),
                  inTurn: true,
                  focus: false,
                  alignment: AlignmentDirectional.topEnd,
                  child: figure == null
                      ? null
                      : Text(figure, maxLines: 1, softWrap: false, style: note),
                ),
              ),
            ],
          ),
        if (_had.meta.isNotEmpty)
          CloudyRowSlot.meta: DefaultTextStyle(
            style: around.style.merge(note),
            child: CloudyOneLine(parts: _had.meta),
          ),
        if (_end != null) CloudyRowSlot.end: const _Place(_Slot.end),
        if (_had.below != null) CloudyRowSlot.below: const _Place(_Slot.below),
      },
    );
    final height = story ? CloudyControls.rowStory : CloudyControls.rowNamed;
    const padding = EdgeInsets.symmetric(horizontal: CloudySpace.inset);
    final spoken = [
      if (widget.semanticLabel case final label?) ...[
        label,
        ?more,
      ] else ...[
        widget.title,
        ?widget.note,
        ?widget.ask?.what,
        ?more,
        ?widget.ask?.risk?.reason,
        ?widget.time,
      ],
    ].join(', ');
    final part = CloudyPartMenu(
      menu: widget.menu,
      panel: widget.panel,
      onPressed: widget.onPressed,
      semanticLabel: spoken,
      builder: (context, onPressed) => onPressed == null
          ? CloudyBlockRow(minHeight: height, padding: padding, child: content)
          : CloudyBlockRow.pressable(
              id: id,
              onPressed: onPressed,
              semanticLabel: spoken,
              selected: widget.selected,
              focusNode: widget.focusNode,
              minHeight: height,
              padding: padding,
              child: content,
            ),
    );
    return _Hosting(
      part: part,
      end: guest(_end, _endOn),
      below: guest(_had.below, _belowOn),
      gone: {
        if (_gone.contains(CloudyRowSlot.end)) _Slot.end,
        if (_gone.contains(CloudyRowSlot.below)) _Slot.below,
      },
    );
  }
}

enum _Slot { part, end, below }

/// The row, and what in it is pressed by itself. A guest is a child of this
/// box, so its touches and its words are its own and not the row's; the row's
/// content keeps a [_Place] for it and draws it there, so it goes with the row
/// into the page.
class _Hosting extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _Hosting({
    required this.part,
    required this.end,
    required this.below,
    required this.gone,
  });

  final Widget part;
  final Widget? end;
  final Widget? below;

  /// Who is only there until it has faded: nobody can press or hear it.
  final Set<_Slot> gone;

  bool _guest(_Slot slot, Widget? guest) =>
      guest != null && !gone.contains(slot);

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget? childForSlot(_Slot slot) => switch (slot) {
    _Slot.part => _InOrder(
      place: _guest(_Slot.end, end) || _guest(_Slot.below, below) ? 0 : null,
      child: part,
    ),
    _Slot.end => end == null ? null : _InOrder(place: 1, child: end),
    _Slot.below => below == null ? null : _InOrder(place: 2, child: below),
  };

  @override
  _RenderHosting createRenderObject(BuildContext context) =>
      _RenderHosting()..lose(gone);

  @override
  void updateRenderObject(BuildContext context, _RenderHosting renderObject) =>
      renderObject.lose(gone);
}

/// The place a screen reader finds [child] at in its row. The touch rings of
/// two overlap, which would mix them up by where they lie. A null [place] says
/// nothing, so a row can take a guest in and stay the same row.
class _InOrder extends SingleChildRenderObjectWidget {
  const _InOrder({required this.place, required super.child});

  final double? place;

  @override
  _RenderInOrder createRenderObject(BuildContext context) =>
      _RenderInOrder(place);

  @override
  void updateRenderObject(BuildContext context, _RenderInOrder renderObject) =>
      renderObject.stand(place);
}

class _RenderInOrder extends RenderProxyBox {
  _RenderInOrder(this._place);

  double? _place;
  void stand(double? value) {
    if (value == _place) return;
    _place = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_place case final place?) {
      config
        ..isSemanticBoundary = true
        ..explicitChildNodes = true
        ..sortKey = OrdinalSortKey(place);
    }
  }
}

class _RenderHosting extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox>
    implements CloudyRowHost {
  @override
  RenderBox get row => _part;

  Set<_Slot> _gone = const {};
  void lose(Set<_Slot> value) {
    if (setEquals(value, _gone)) return;
    _gone = value;
    markNeedsSemanticsUpdate();
  }

  // Whether the row holds the end back: what it answers is cut beside it.
  // Nobody sees, presses or hears it then.
  bool _held = false;

  bool _lost(_Slot slot) =>
      _gone.contains(slot) || (slot == _Slot.end && _held);

  bool get _hosts => [
    _Slot.end,
    _Slot.below,
  ].any((slot) => childForSlot(slot) != null && !_lost(slot));

  // One thing to a screen reader, so that the order of what is in it is its
  // own and not sorted in among the other rows.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (!_hosts) return;
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final slot in _Slot.values) {
      if (_lost(slot)) continue;
      if (childForSlot(slot) case final child?) visitor(child);
    }
  }

  final Map<_Slot, _RenderPlace> _places = {};

  RenderBox get _part => childForSlot(_Slot.part)!;

  // The order a screen reader takes: the row, then what is pressed in it.
  @override
  Iterable<RenderBox> get children => [
    for (final slot in _Slot.values) ?childForSlot(slot),
  ];

  void _need(_Slot slot, Size size) {
    final place = _places[slot];
    if (place == null || place.need == size) return;
    // A copy: in debug a box's size stays bound to the box.
    invokeLayoutCallback<BoxConstraints>((_) => place.need = Size.copy(size));
  }

  @override
  void performLayout() {
    final end = childForSlot(_Slot.end);
    if (end != null) {
      end.layout(constraints.loosen(), parentUsesSize: true);
      _need(_Slot.end, end.size);
    }
    _part.layout(constraints, parentUsesSize: true);
    final held = _places[_Slot.end]?.held ?? false;
    if (held != _held) {
      _held = held;
      markNeedsSemanticsUpdate();
    }
    // The one below is as wide as the texts, which only the row knows.
    final below = childForSlot(_Slot.below);
    final width = _places[_Slot.below]?.width;
    if (below != null && width != null) {
      below.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      _need(_Slot.below, below.size);
      _part.layout(constraints, parentUsesSize: true);
    }
    size = constraints.constrain(_part.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_part.getDryLayout(constraints));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _part.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _part.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _part.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _part.getMaxIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _part.getDistanceToActualBaseline(baseline);

  _Slot _slotOf(RenderObject child) =>
      _Slot.values.firstWhere((slot) => identical(childForSlot(slot), child));

  // A guest that draws itself anew is drawn by the row, which may be drawn by
  // a page.
  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    for (final place in _places.values) {
      place.markNeedsPaint();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.paintChild(_part, offset);

  void _paintGuest(_Slot slot, PaintingContext context, Offset offset) {
    final guest = childForSlot(slot);
    if (guest != null) context.paintChild(guest, offset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final place = _places[_slotOf(child)];
    if (place != null) transform.multiply(place.getTransformTo(this));
  }

  @override
  bool paintsChild(RenderBox child) {
    final slot = _slotOf(child);
    if (slot == _Slot.part) return true;
    // One that fades is nothing to act on any more.
    if (_lost(slot)) return false;
    RenderObject? at = _places[slot];
    if (at == null) return false;
    for (var up = at.parent; up != null; at = up, up = up.parent) {
      if (!up.paintsChild(at!)) return false;
      if (identical(up, this)) return true;
    }
    return false;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final slot in const [_Slot.end, _Slot.below]) {
      final guest = childForSlot(slot);
      final place = _places[slot];
      if (guest == null || place == null || _lost(slot)) continue;
      final hit = result.addWithPaintTransform(
        transform: place.getTransformTo(this),
        position: position,
        hitTest: (result, at) => guest.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return _part.hitTest(result, position: position);
  }
}

/// Where a guest lies in the row's content.
class _Place extends LeafRenderObjectWidget {
  const _Place(this.slot);

  final _Slot slot;

  @override
  _RenderPlace createRenderObject(BuildContext context) => _RenderPlace(slot);
}

class _RenderPlace extends RenderBox {
  _RenderPlace(this.slot);

  final _Slot slot;
  _RenderHosting? _host;
  RenderCloudyRowContent? _row;

  /// Whether the row holds its guest back.
  bool get held => slot == _Slot.end && (_row?.held ?? false);

  /// The room its guest takes.
  Size get need => _need;
  Size _need = Size.zero;
  set need(Size value) {
    if (value == _need) return;
    _need = value;
    markNeedsLayout();
  }

  /// How wide the row lets it be; null before it is laid out.
  double? width;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var up = parent;
    while (up != null && up is! _RenderHosting) {
      if (up is RenderCloudyRowContent) _row = up;
      up = up.parent;
    }
    _host = up as _RenderHosting?;
    _host?._places[slot] = this;
  }

  @override
  void detach() {
    if (identical(_host?._places[slot], this)) _host!._places.remove(slot);
    _host = null;
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_need);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      slot == _Slot.end ? _need.width : 0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      slot == _Slot.end ? _need.width : 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _need.height;

  @override
  double computeMinIntrinsicHeight(double width) => _need.height;

  @override
  void performLayout() {
    if (constraints.hasBoundedWidth) width = constraints.maxWidth;
    size = constraints.constrain(_need);
  }

  // The guest may bring layers that nothing round this box knows of.
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      _host?._paintGuest(slot, context, offset);
}
