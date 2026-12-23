// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField: the field family (components.css "---- Inputs ----" `.field`,
// `.field-label`, `.field-hint`, `.field-error`). One widget that stacks a
// sentence-case label over a control, then a hint or an error, on the web's
// 8px gap. The control owns its own semantics; this is the visual scaffold.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the field family: label, control, then hint or error.
class CloudyField extends StatefulWidget {
  /// Constructs a [CloudyField].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyField({
    required this.child,
    super.key,
    this.label,
    this.hint,
    this.error,
    this.errorIcon,
  });

  /// The control the field labels (an input, a select trigger, any widget).
  final Widget child;

  /// The sentence-case label, 12px 500 text3.
  final String? label;

  /// The supporting hint under the control, 12px text4. Hidden when [error] is
  /// set (the web shows one line, and an error outranks a hint).
  final String? hint;

  /// The validation error, 12px danger, with [errorIcon] leading when set.
  final String? error;

  /// The 14px danger glyph before [error] (the web's `.field-error` icon slot).
  final Widget? errorIcon;

  @override
  State<CloudyField> createState() => _CloudyFieldState();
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
  // ignore: unnecessary_type_name_in_constructor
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
    final hint = widget.hint;
    final error = widget.error;
    final child = widget.child;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          Text(label, style: CloudyType.fieldLabel.copyWith(color: p.text3)),
          const SizedBox(height: CloudySpace.s2),
        ],
        child,
        if (error != null) ...[
          const SizedBox(height: CloudySpace.s2),
          _errorLine(p, error),
        ] else if (hint != null) ...[
          const SizedBox(height: CloudySpace.s2),
          Text(
            hint,
            style: CloudyType.sm.copyWith(color: p.text4, height: 1.55),
          ),
        ],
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

  Widget _errorLine(CloudyPalette p, String error) {
    final icon = widget.errorIcon;
    return Row(
      children: [
        if (icon != null) ...[
          IconTheme(
            data: IconThemeData(color: p.danger, size: 14),
            child: SizedBox(width: 14, height: 14, child: icon),
          ),
          const SizedBox(width: CloudySpace.s1),
        ],
        Expanded(
          child: Text(
            error,
            style: CloudyType.sm.copyWith(color: p.danger, height: 1.55),
          ),
        ),
      ],
    );
  }
}

class _CloudyFieldMerge extends SingleChildRenderObjectWidget {
  /// Constructs the merge.
  // ignore: unnecessary_type_name_in_constructor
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
  // ignore: unnecessary_type_name_in_constructor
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
