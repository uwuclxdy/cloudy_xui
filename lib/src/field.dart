// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField: a control with its label and its note, and CloudyFieldNote: that
// note alone, for any control. A text field takes both into its own box
// (field_seat.dart); round any other control they stand over it and under it.
// The control owns its own semantics; the field adds its words to them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/plain_marks.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A control with its label, and a note when there is one to give.
///
/// Round a `CloudyInput` all of it is one box: the label stands over the words,
/// the note under them, and a finger anywhere on it lands in the words. The
/// note takes the place of the hint without moving anything, as long as it is
/// no longer than the hint.
///
/// ```dart
/// CloudyField(
///   label: 'Address',
///   error: wrong ? 'Enter a name and a port.' : null,
///   child: CloudyInput(controller: address, invalid: wrong),
/// )
/// ```
class CloudyField extends StatefulWidget {
  /// Constructs a [CloudyField].
  const CloudyField({
    required this.child,
    super.key,
    this.label,
    this.hint,
    this.error,
    this.done,
    this.errorIcon,
  });

  /// The control the field labels (an input, a select trigger, any widget).
  final Widget child;

  /// What the control is for, over it.
  final String? label;

  /// See [CloudyFieldNote.hint].
  final String? hint;

  /// See [CloudyFieldNote.error].
  final String? error;

  /// See [CloudyFieldNote.done].
  final String? done;

  /// The mark before [error]; null draws the package's own.
  final Widget? errorIcon;

  @override
  State<CloudyField> createState() => _CloudyFieldState();
}

/// The small line under a control: what is wrong with it, what has just
/// happened, or what helps to fill it in. It takes no room while there is
/// nothing to say, unfolds when there is, and one line crosses over into the
/// next.
///
/// ```dart
/// CloudyFieldNote(
///   error: failed ? 'Not saved. The computer is offline.' : null,
///   done: saved ? 'Saved.' : null,
/// )
/// ```
///
/// The most urgent one shows: [error], else [done], else [hint]. A screen
/// reader hears the first two as they come. With the [focusNode] of a field a
/// finger on the note writes in that field.
class CloudyFieldNote extends StatelessWidget {
  /// Constructs a [CloudyFieldNote].
  const CloudyFieldNote({
    super.key,
    this.error,
    this.done,
    this.hint,
    this.focusNode,
  }) : errorIcon = null,
       _speaks = true,
       _gap = CloudySpace.line,
       _focusOf = null;

  // A field's note is part of the control's own node: a live region there
  // would say the whole control again on every letter.
  const CloudyFieldNote._(
    this._gap,
    this._speaks,
    this.error,
    this.done,
    this.hint,
    this.errorIcon,
    this._focusOf,
  ) : focusNode = null;

  /// What is wrong, in red until it is right.
  final String? error;

  /// What has just happened, quietly: 'Copied.'. The app takes it away again.
  final String? done;

  /// What helps to fill the control in.
  final String? hint;

  /// The mark before [error]; null draws the package's own.
  final Widget? errorIcon;

  /// What the field under which the note stands takes its focus with.
  final FocusNode? focusNode;

  final bool _speaks;
  final double _gap;
  final FocusNode? Function()? _focusOf;

  // As a tap on the field does it, with the keyboard back where only that had
  // gone.
  static void _write(FocusNode field) {
    final words = field.context?.findAncestorStateOfType<EditableTextState>();
    words == null ? field.requestFocus() : words.requestKeyboard();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final (kind, words, color, mark) = switch ((error, done, hint)) {
      (final error?, _, _) => (
        #error,
        error,
        p.dangerText,
        errorIcon ?? CloudyNoteLine.wrong,
      ),
      (_, final done?, _) => (
        #done,
        done,
        p.text4,
        const CloudyIcon(CloudyIcons.check),
      ),
      (_, _, final hint) => (#hint, hint, p.text4, null),
    };
    final note = _HintRoom(
      hint: hint,
      shown: hint != null && kind == #hint,
      text: MediaQuery.textScalerOf(context),
      child: CloudySwap(
        room: CloudySwapRoom.glides,
        inTurn: true,
        child: words == null
            ? null
            : CloudyNoteLine(
                words,
                key: ValueKey<(Symbol, String)>((kind, words)),
                color: color,
                mark: mark,
                gap: _gap,
                live: _speaks && mark != null,
              ),
      ),
    );
    final read = _focusOf ?? (focusNode == null ? null : () => focusNode);
    if (read == null) return note;
    return CloudyNoteTap(
      onTap: () {
        if (read() case final field?) _write(field);
      },
      child: note,
    );
  }
}

/// A field's label, as [CloudyField] draws it, with what has just happened at
/// the end of its line: under the control it would push the button that was
/// pressed away from the finger. Internal.
Widget cloudyFieldLabel(BuildContext context, CloudySay says) {
  final color = CloudyTokens.of(context).palette.text4;
  final done = says.error == null ? says.done : null;
  return CloudyPair(
    gap: 0,
    text: Text(says.label!, style: CloudyType.word.copyWith(color: color)),
    end: CloudySwap(
      inTurn: true,
      focus: false,
      child: done == null
          ? null
          : Padding(
              key: ValueKey(done),
              padding: const EdgeInsetsDirectional.only(
                start: CloudySpace.between,
              ),
              child: IntrinsicWidth(
                child: CloudyNoteLine(
                  done,
                  color: color,
                  mark: const CloudyIcon(CloudyIcons.check),
                  gap: 0,
                ),
              ),
            ),
    ),
  );
}

/// A field's note under its control, as [CloudyField] draws it. Internal.
CloudyFieldNote cloudyFieldNote(
  CloudySay w,
  double gap, {
  required bool speaks,
  FocusNode? Function()? focus,
}) => CloudyFieldNote._(
  gap,
  speaks,
  w.error,
  w.label == null ? w.done : null,
  w.hint,
  w.errorIcon,
  focus,
);

/// A note that belongs to a field's words: a finger on it goes on writing
/// there. Internal.
class CloudyNoteTap extends StatelessWidget {
  /// Sends a tap on [child] to [onTap].
  const CloudyNoteTap({required this.onTap, required this.child, super.key});

  /// Goes on writing.
  final VoidCallback onTap;

  /// The note.
  final Widget child;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      child: child,
    ),
  );
}

/// Keeps the room a hint had while something shorter stands in its place, so
/// that a mistake moves nothing that a finger is on its way to.
class _HintRoom extends SingleChildRenderObjectWidget {
  const _HintRoom({
    required this.hint,
    required this.shown,
    required this.text,
    required super.child,
  });

  /// The hint there is to come back to.
  final String? hint;

  /// Whether it is what shows now.
  final bool shown;

  /// The reader's text size, at which the room was taken.
  final TextScaler text;

  @override
  _RenderHintRoom createRenderObject(BuildContext context) =>
      _RenderHintRoom(this);

  @override
  void updateRenderObject(BuildContext context, _RenderHintRoom renderObject) =>
      renderObject.said = this;
}

class _RenderHintRoom extends RenderProxyBox {
  _RenderHintRoom(this._said);

  _HintRoom _said;
  double _wide = double.nan;

  // The height of the hint, known from the first time something took its place;
  // and how high it was drawn last, which is less while it still comes.
  double _kept = 0;
  double _last = 0;

  /// Takes the widget's values.
  _HintRoom get said => _said;
  set said(_HintRoom value) {
    final was = _said;
    _said = value;
    if (was.hint == value.hint &&
        was.shown == value.shown &&
        was.text == value.text) {
      return;
    }
    if (was.hint != value.hint || was.text != value.text) {
      _kept = 0;
    } else if (was.shown && _kept == 0) {
      _kept = _last;
    }
    markNeedsLayout();
  }

  double _high(double child) => math.max(child, _kept);

  @override
  void performLayout() {
    final child = this.child!..layout(constraints, parentUsesSize: true);
    if (_wide != constraints.maxWidth) _kept = 0;
    _wide = constraints.maxWidth;
    if (_said.shown) _last = child.size.height;
    size = constraints.constrain(
      Size(child.size.width, _high(child.size.height)),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child!.getDryLayout(constraints);
    return constraints.constrain(Size(child.width, _high(child.height)));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _high(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _high(super.computeMaxIntrinsicHeight(width));
}

/// One line of a note: [mark] beside its first line, then the words. Internal:
/// the code field builds its message with it.
class CloudyNoteLine extends StatelessWidget {
  /// The line saying [words].
  const CloudyNoteLine(
    this.words, {
    required this.color,
    super.key,
    this.mark,
    this.gap = CloudySpace.line,
    this.live = false,
  });

  /// The mark of a mistake: the one everything has that broke off.
  static const Widget wrong = CloudyPlainMark(CloudyMarkState.stopped);

  /// What it says.
  final String words;

  /// The colour of the words and the mark.
  final Color color;

  /// What stands before the words.
  final Widget? mark;

  /// The space over the line.
  final double gap;

  /// Whether a screen reader says it as it comes.
  final bool live;

  static const double _markSize = CloudyControls.glyphInText;

  @override
  Widget build(BuildContext context) {
    final style = CloudyType.note.copyWith(color: color);
    final scale =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) /
        style.fontSize!;
    final size = _markSize * scale;
    final line = Padding(
      padding: EdgeInsets.only(top: gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.line,
        children: [
          if (mark != null)
            SizedBox(
              width: size,
              height: style.fontSize! * scale * style.height!,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(color: color, size: size),
                  child: SizedBox.square(dimension: size, child: mark),
                ),
              ),
            ),
          Expanded(child: Text(words, style: style)),
        ],
      ),
    );
    return live
        ? Semantics(container: true, liveRegion: true, child: line)
        : line;
  }
}

/// The controls mounted under one [CloudyField] that keep semantics nodes of
/// their own (`CloudyCodeField`'s message is a live region): while one is
/// mounted the field sends its column unmerged, so the label, the message and
/// that live region stay apart instead of folding into one node. It notifies
/// when the first arrives and the last leaves. Internal.
final class CloudyFieldSemantics extends ChangeNotifier {
  int _count = 0;

  /// Whether a control that keeps its own semantics sits under the field.
  bool get any => _count > 0;

  /// One such control mounted under the field.
  void add() {
    if (_count++ == 0) notifyListeners();
  }

  /// One such control left the field.
  void remove() {
    if (--_count == 0) notifyListeners();
  }
}

/// The counters of the [CloudyField]s above a context, nearest first: a
/// control that keeps its own semantics counts itself into every one, so no
/// field above it merges however deep the control sits. Internal.
class CloudyFieldScope extends InheritedWidget {
  /// Constructs the scope.
  const CloudyFieldScope._({required this.semantics, required super.child});

  /// Every enclosing field's counter, nearest first.
  final List<CloudyFieldSemantics> semantics;

  /// The counters above [context]; none outside a field.
  static List<CloudyFieldSemantics> above(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CloudyFieldScope>()
          ?.semantics ??
      const [];

  @override
  bool updateShouldNotify(CloudyFieldScope oldWidget) =>
      !listEquals(semantics, oldWidget.semantics);
}

/// Counts a control that keeps its own semantics into the fields above
/// [context] and out of those in [counted] it left; returns the fields it now
/// counts in. Internal.
List<CloudyFieldSemantics> cloudyFieldRecount(
  BuildContext context,
  List<CloudyFieldSemantics> counted,
) {
  final now = CloudyFieldScope.above(context);
  if (listEquals(now, counted)) return counted;
  for (final field in counted) {
    field.remove();
  }
  for (final field in now) {
    field.add();
  }
  return now;
}

/// Takes a control out of the fields in [counted] ([cloudyFieldRecount]) and
/// returns the empty list it now counts in. Called from `deactivate`, before
/// the frame's semantics pass: `dispose` runs after it, so the frame a control
/// leaves in would still keep the merge off. Internal.
List<CloudyFieldSemantics> cloudyFieldUncount(
  List<CloudyFieldSemantics> counted,
) {
  for (final field in counted) {
    field.remove();
  }
  return const [];
}

class _CloudyFieldState extends State<CloudyField> {
  final CloudyFieldSemantics _semantics = CloudyFieldSemantics();
  final CloudyFieldSeat _seat = CloudyFieldSeat();

  @override
  void dispose() {
    _semantics.dispose();
    _seat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The label, hint and error fold into the control's node, unless a control
    // under the field keeps nodes of its own (`CloudyCodeField`'s message live
    // region): a merge would fold that node in and double what it announces.
    // The control counts itself into every field above it, however deep, so a
    // widget between the two changes nothing.
    final words = (
      label: widget.label,
      hint: widget.hint,
      error: widget.error,
      done: widget.done,
      errorIcon: widget.errorIcon,
    );
    return CloudyFieldScope._(
      semantics: [_semantics, ...CloudyFieldScope.above(context)],
      child: _CloudyFieldMerge(
        semantics: _semantics,
        child: _Round(
          label: widget.label == null
              ? null
              : _Outside(
                  _seat,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: CloudySpace.line),
                    child: cloudyFieldLabel(context, words),
                  ),
                ),
          control: CloudyFieldSay(
            seat: _seat,
            words: words,
            child: widget.child,
          ),
          note: _Outside(
            _seat,
            child: cloudyFieldNote(
              words,
              CloudySpace.line,
              speaks: false,
              focus: () => _seat.focus,
            ),
          ),
        ),
      ),
    );
  }
}

/// What a field shows itself, while no box under it does.
class _Outside extends StatelessWidget {
  const _Outside(this.seat, {required this.child});

  final CloudyFieldSeat seat;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: seat,
    builder: (context, child) => seat.taken
        ? const SizedBox.shrink()
        : ExcludeSemantics(excluding: seat.carried, child: child),
    child: child,
  );
}

enum _Part { control, label, note }

/// A column of the label, the control and the note. The control is built first:
/// it says whether the other two stand here at all.
class _Round extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _Round({
    required this.label,
    required this.control,
    required this.note,
  });

  final Widget? label;
  final Widget control;
  final Widget note;

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget? childForSlot(_Part slot) => switch (slot) {
    _Part.control => control,
    _Part.label => label,
    _Part.note => note,
  };

  @override
  _RenderRound createRenderObject(BuildContext context) => _RenderRound();
}

class _RenderRound extends RenderBox
    with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  @override
  Iterable<RenderBox> get children => [
    ?childForSlot(_Part.label),
    ?childForSlot(_Part.control),
    ?childForSlot(_Part.note),
  ];

  // Each as wide as the place and as high as it likes.
  Size _lay(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) lay,
    void Function(RenderBox child, double top) put,
  ) {
    final wide = constraints.hasBoundedWidth
        ? BoxConstraints.tightFor(width: constraints.maxWidth)
        : const BoxConstraints();
    var top = 0.0;
    var width = 0.0;
    for (final child in children) {
      final size = lay(child, wide);
      put(child, top);
      top += size.height;
      width = math.max(width, size.width);
    }
    return constraints.constrain(Size(width, top));
  }

  @override
  void performLayout() => size = _lay(
    constraints,
    ChildLayoutHelper.layoutChild,
    (child, top) =>
        (child.parentData! as BoxParentData).offset = Offset(0, top),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _lay(constraints, ChildLayoutHelper.dryLayoutChild, (_, _) {});

  double _widest(double Function(RenderBox) width) =>
      children.fold(0, (widest, child) => math.max(widest, width(child)));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => children.fold(
    0,
    (sum, child) => sum + child.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => children.fold(
    0,
    (sum, child) => sum + child.getMaxIntrinsicHeight(width),
  );

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    for (final child in children) {
      final line = child.getDistanceToActualBaseline(baseline);
      if (line != null) {
        return line + (child.parentData! as BoxParentData).offset.dy;
      }
    }
    return null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}

class _CloudyFieldMerge extends SingleChildRenderObjectWidget {
  /// Constructs the merge.
  const _CloudyFieldMerge({required this.semantics, required super.child});

  final CloudyFieldSemantics semantics;

  @override
  _RenderCloudyFieldMerge createRenderObject(BuildContext context) =>
      _RenderCloudyFieldMerge(semantics);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCloudyFieldMerge renderObject,
  ) => renderObject.semantics = semantics;
}

/// Merges its subtree into one node as `MergeSemantics` does, while no control
/// under it keeps nodes of its own. The merge is read when the semantics are
/// built, after those controls have counted themselves in, so the frame they
/// mount in already reads right. Internal.
class _RenderCloudyFieldMerge extends RenderProxyBox {
  /// Constructs the merge.
  _RenderCloudyFieldMerge(this._semantics);

  CloudyFieldSemantics _semantics;

  /// The field whose controls this merge follows.
  CloudyFieldSemantics get semantics => _semantics;
  set semantics(CloudyFieldSemantics value) {
    if (identical(value, _semantics)) return;
    if (attached) _semantics.removeListener(markNeedsSemanticsUpdate);
    _semantics = value;
    if (attached) value.addListener(markNeedsSemanticsUpdate);
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _semantics.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    _semantics.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  // No boundary and no annotation while a control keeps its own nodes: the
  // field then forms no node of its own and adds nothing to the tree.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (semantics.any) return;
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true;
  }
}
