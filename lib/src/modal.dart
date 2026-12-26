// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyModal: the dialog, a small task over the page, opened as a route by
// showCloudyModal, which resolves to the value passed to Navigator.pop. It is
// one block as wide as the page's column: a title, a body that scrolls where it
// is too long, and what is done with it on the last line. How it comes out of
// what was pressed is dialog_route.dart's.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/dialog_parts.dart';
import 'package:cloudy_xui/src/dialog_route.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

/// The dialog's content: a [head], a [body] that scrolls when it is too long,
/// and [actions], the last of which is what the dialog is for.
///
/// ```dart
/// final renamed = await showCloudyModal<String>(
///   context: context,
///   from: 'name',
///   builder: (context) => CloudyModal(
///     head: const Text('Name'),
///     nested: true,
///     body: CloudyInput(
///       controller: name,
///       semanticLabel: 'Name',
///       autofocus: true,
///     ),
///     actions: [
///       CloudyButton(
///         label: 'Cancel',
///         variant: CloudyButtonVariant.secondary,
///         onPressed: () => Navigator.pop(context),
///       ),
///       CloudyButton(
///         label: 'Save',
///         variant: CloudyButtonVariant.fill,
///         onPressed: () => Navigator.pop(context, name.text),
///       ),
///     ],
///   ),
/// );
/// ```
///
/// A question with nothing to fill in or look at is a `showCloudyAlert`.
class CloudyModal extends StatelessWidget {
  /// Constructs a [CloudyModal].
  const CloudyModal({
    required this.body,
    super.key,
    this.head,
    this.actions = const [],
    this.nested = false,
  });

  /// The title, announced as a header; on iOS and macOS it names the dialog.
  final Widget? head;

  /// What it says or holds, scrolling when it is higher than the screen lets
  /// it be.
  final Widget body;

  /// What can be done with it. The last one is what the dialog is for: it takes
  /// the room the others leave on their line, and stands on top where each has
  /// a line of its own.
  final List<Widget> actions;

  /// Whether [body] is a block or a field with a ground of its own: it then
  /// lies closer to the dialog's edge than words do.
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final head = this.head;
    final side = nested ? CloudySpace.nested : CloudySpace.inset;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (head != null) CloudyDialogHead(child: head),
        Flexible(
          child: CloudyDialogWords.body(
            // The title and the answers stay outside the fade at its edges.
            child: CloudyScrollFade(
              axis: Axis.vertical,
              child: SingleChildScrollView(
                key: const ValueKey('cloudyModalBody'),
                padding: EdgeInsets.fromLTRB(
                  side,
                  head == null
                      ? side
                      : nested
                      ? CloudySpace.action
                      : CloudySpace.nested,
                  side,
                  actions.isEmpty ? side : 0,
                ),
                child: DefaultTextStyle.merge(
                  style: CloudyType.reading.copyWith(
                    color: CloudyTokens.of(context).palette.text2,
                  ),
                  child: body,
                ),
              ),
            ),
          ),
        ),
      ],
    );
    if (actions.isEmpty) return words;
    return CloudyDialogRoom(
      words: words,
      answers: SingleChildScrollView(
        key: const ValueKey('cloudyModalActions'),
        // The body alone keeps the route's primary controller, which PageDown
        // scrolls with focus outside both: a second position on it fails a
        // ScrollAction from there.
        primary: false,
        padding: EdgeInsets.fromLTRB(
          CloudySpace.nested,
          nested ? CloudySpace.nested : CloudySpace.answers,
          CloudySpace.nested,
          CloudySpace.nested,
        ),
        child: CloudyDialogAnswers(children: actions),
      ),
    );
  }
}

/// Shows the dialog [builder] returns (a [CloudyModal], as a rule) over the
/// page. A tap beside it, Escape and back close it when [barrierDismissible];
/// one that may not be left that way gives a little under them and stays.
/// Resolves to the value passed to [Navigator.pop], or null.
///
/// Called while a part of the page is being pressed, the dialog grows out of
/// that part, stands where it is and closes back into it. [from] names another
/// one, or the same after a wait: its id (`CloudyBlockRow.id`,
/// `CloudyPressable.id`). With none in sight it rises to the foot of the
/// screen.
Future<T?> showCloudyModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Object? from,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) => cloudyPushModal<T>(
  context: context,
  builder: builder,
  from: from,
  pressed: CloudyOpener.firing,
  barrierDismissible: barrierDismissible,
  useRootNavigator: useRootNavigator,
  routeSettings: routeSettings,
);

/// Pushes the modal route [showCloudyModal] pushes; [pressed] is the part whose
/// press asks for it, [backValue] the value a back closes a non-dismissible
/// modal with (the alert's cancel action). Internal.
Future<T?> cloudyPushModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required CloudyOpener? pressed,
  required bool barrierDismissible,
  Object? from,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  ({T value})? backValue,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    CloudyModalRoute<T>(
      builder: builder,
      opener: context,
      from: from,
      pressed: pressed,
      after: CloudyModalRoute.answeredOn(navigator, pressed: pressed),
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      settings: routeSettings,
      backValue: backValue,
    ),
  );
}
