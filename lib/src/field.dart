// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField: a control with its label over it and its note under it, and
// CloudyFieldNote: that note alone, for any control. The control owns its own
// semantics; the field adds its words to them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A control under its label, with a note under it when there is one to give.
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
/// reader hears the first two as they come.
class CloudyFieldNote extends StatelessWidget {
  /// Constructs a [CloudyFieldNote].
  const CloudyFieldNote({super.key, this.error, this.done, this.hint})
    : errorIcon = null,
      _speaks = true;

  // A field's note is part of the control's own node: a live region there
  // would say the whole control again on every letter.
  const CloudyFieldNote._inField({
    required this.error,
    required this.done,
    required this.hint,
    required this.errorIcon,
  }) : _speaks = false;

  /// What is wrong, in red until it is right.
  final String? error;

  /// What has just happened, quietly: 'Copied.'. The app takes it away again.
  final String? done;

  /// What helps to fill the control in.
  final String? hint;

  /// The mark before [error]; null draws the package's own.
  final Widget? errorIcon;

  final bool _speaks;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final (kind, words, color, mark) = switch ((error, done, hint)) {
      (final error?, _, _) => (
        #error,
        error,
        p.dangerText,
        errorIcon ?? const CloudyIcon(CloudyIcons.error),
      ),
      (_, final done?, _) => (
        #done,
        done,
        p.text4,
        const CloudyIcon(CloudyIcons.check),
      ),
      (_, _, final hint) => (#hint, hint, p.text4, null),
    };
    return CloudySwap(
      room: CloudySwapRoom.glides,
      inTurn: true,
      child: words == null
          ? null
          : CloudyNoteLine(
              words,
              key: ValueKey<(Symbol, String)>((kind, words)),
              color: color,
              mark: mark,
              live: _speaks && mark != null,
            ),
    );
  }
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
    this.live = false,
  });

  /// What it says.
  final String words;

  /// The colour of the words and the mark.
  final Color color;

  /// What stands before the words.
  final Widget? mark;

  /// Whether a screen reader says it as it comes.
  final bool live;

  static const double _markSize = 14;

  @override
  Widget build(BuildContext context) {
    final style = CloudyType.note.copyWith(color: color);
    final line = Padding(
      padding: const EdgeInsets.only(top: CloudySpace.line),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.line,
        children: [
          if (mark != null)
            SizedBox(
              width: _markSize,
              height:
                  MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                  style.height!,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(color: color, size: _markSize),
                  child: SizedBox.square(dimension: _markSize, child: mark),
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

  @override
  void dispose() {
    _semantics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final label = widget.label;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(
            bottom: label == null ? 0 : CloudySpace.line,
          ),
          child: label == null
              ? null
              : Text(label, style: CloudyType.group.copyWith(color: p.text2)),
        ),
        widget.child,
        CloudyFieldNote._inField(
          error: widget.error,
          done: widget.done,
          hint: widget.hint,
          errorIcon: widget.errorIcon,
        ),
      ],
    );
    // The label, hint and error fold into the control's node as the web's
    // `<label for>` / `aria-describedby` pair does, unless a control under the
    // field keeps nodes of its own (`CloudyCodeField`'s message live region):
    // a merge would fold that node in and double what it announces. The
    // control counts itself into every field above it, however deep, so a
    // widget between the two changes nothing.
    return CloudyFieldScope._(
      semantics: [_semantics, ...CloudyFieldScope.above(context)],
      child: _CloudyFieldMerge(semantics: _semantics, child: column),
    );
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
