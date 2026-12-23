// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: a short question whose answers are buttons, resolving to
// the picked answer's value. On iOS 26+ (Liquid Glass, Reduce Transparency or
// not) it is Apple's own UIAlertController (`ios/.../NativeAlert.swift`): the
// call waits for the glass probe's answer, then sends the title, the message
// and the actions as data (`presentAlert` on the plugin's channel); the reply
// is the picked action's index. Everywhere else it is the package's modal: the
// title as its head, the message as its body (none without one), the actions as
// buttons, cancel secondary, destructive danger, a preferred normal one fill,
// every other primary, a long label wrapping inside its button. Three or more
// actions, or two that do not fit one row, stack at the full width; cancel
// leads a row and ends a stack, as on Apple's alert, whatever order the app
// passes; past its height cap the alert scrolls. Dismissal is Apple's rule
// on every platform: no scrim tap; Escape and back run the cancel action; an
// alert with no cancel action stays up until a pick. On Android a back drag
// over an alert with a cancel action scrubs the modal's exit (modal.dart).
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/toast.dart' show cloudyToastHold;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What an alert's action does, which sets how it shows.
enum CloudyAlertRole {
  /// An answer: Apple's default style; ours a primary button, the preferred
  /// one fill.
  normal,

  /// Backs out: Apple's cancel style; ours a secondary button. Escape and
  /// back run it.
  cancel,

  /// Destroys or deletes: Apple's destructive red; ours a danger button.
  destructive,
}

/// One answer of an alert: its button's [label], and the [value]
/// [showCloudyAlert] resolves to when it is picked.
@immutable
final class CloudyAlertAction<T> {
  /// Constructs an action.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAlertAction({
    required this.label,
    required this.value,
    this.role = CloudyAlertRole.normal,
    this.preferred = false,
  });

  /// The button's label, sentence case.
  final String label;

  /// What the alert resolves to when this action is picked.
  final T value;

  /// What the action does.
  final CloudyAlertRole role;

  /// The answer the alert leads with: Apple's preferred action (its title in
  /// bold), whatever its role; ours fills a preferred normal action and keeps
  /// a cancel or destructive one's tier. At most one per alert.
  final bool preferred;
}

/// Shows an alert asking [title], with [message] under it (an empty one is
/// none), answered by one of [actions], and resolves to the picked action's
/// value.
///
/// ```dart
/// final delete = await showCloudyAlert<bool>(
///   context: context,
///   title: 'Delete project?',
///   message: 'Its files go too.',
///   actions: const [
///     CloudyAlertAction(
///       label: 'Cancel',
///       value: false,
///       role: CloudyAlertRole.cancel,
///     ),
///     CloudyAlertAction(
///       label: 'Delete',
///       value: true,
///       role: CloudyAlertRole.destructive,
///     ),
///   ],
/// );
/// ```
///
/// On iOS 26+ it is Apple's alert; everywhere else the package's modal.
/// Escape and back run the cancel action, the one whose role is
/// [CloudyAlertRole.cancel]; without one they do nothing, and no tap outside
/// closes it. Resolves to null only when something outside the alert closes
/// it (the app popping its route), when [context] is gone before it shows,
/// or when Apple's alert fails, which is reported.
///
/// Throws an [ArgumentError] when [title] is empty (Apple's alert would show
/// none), when [actions] is empty (nothing could close the alert) or when it
/// holds two cancel actions (Apple's alert takes one).
Future<T?> showCloudyAlert<T>({
  required BuildContext context,
  required String title,
  required List<CloudyAlertAction<T>> actions,
  String? message,
}) {
  if (title.isEmpty) {
    throw ArgumentError.value(title, 'title', 'an alert needs a title');
  }
  if (actions.isEmpty) {
    throw ArgumentError.value(actions, 'actions', 'an alert needs an action');
  }
  if (actions.where((action) => action.role == CloudyAlertRole.cancel).length >
      1) {
    throw ArgumentError.value(
      [for (final action in actions) action.label],
      'actions',
      'at most one action cancels, as Apple allows one',
    );
  }
  assert(
    actions.where((action) => action.preferred).length <= 1,
    'showCloudyAlert: at most one action is preferred.',
  );
  return _show(
    context: context,
    title: title,
    // Apple's alert draws an empty message as none (iOS 27.0 simulator,
    // pixel-equal to nil) and whitespace as a blank line, so only empty
    // drops the body.
    message: message == '' ? null : message,
    actions: actions,
  );
}

Future<T?> _show<T>({
  required BuildContext context,
  required String title,
  required String? message,
  required List<CloudyAlertAction<T>> actions,
}) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    // An alert shown before the probe answered would draw ours on a device
    // with Liquid Glass.
    await cloudyGlassProbed();
    if (!context.mounted) return null;
    if (cloudyNativeApple()) {
      // Apple's alert covers the whole Flutter view and pushes no route, its
      // dimming UIKit's own: the toasts fade out and back in on the tint's
      // clock around its reply.
      final toasts = cloudyToastHold(
        context,
        open: () => CloudyMotion.tint,
        close: () => CloudyMotion.tint,
      );
      try {
        return await _presentApple(
          title: title,
          message: message,
          actions: actions,
          dark: Theme.of(context).brightness == Brightness.dark,
          // The light theme's deeper sapphire in both themes, as the native
          // fill button: iOS 27 paints the tint as the preferred action's
          // fill under Apple's white title, 1.73:1 on the dark theme's
          // accentText on the iOS 27.0 simulator.
          tint: cloudyLatte.accentHover,
        );
      } finally {
        toasts?.release();
      }
    }
  }
  final cancel = actions
      .where((action) => action.role == CloudyAlertRole.cancel)
      .firstOrNull;
  // The route never pops itself on back: back pops it with the cancel
  // action's value, so a pop from outside the alert alone reads null.
  return await cloudyPushModal<T>(
    context: context,
    barrierDismissible: false,
    backValue: cancel == null ? null : (value: cancel.value),
    builder: (context) =>
        CloudyAlertPanel<T>(title: title, message: message, actions: actions),
  );
}

const MethodChannel _channel = MethodChannel('cloudy_xui');

/// Presents Apple's alert with the actions as data and resolves to the
/// value of the action whose index native replies with.
Future<T?> _presentApple<T>({
  required String title,
  required String? message,
  required List<CloudyAlertAction<T>> actions,
  required bool dark,
  required Color tint,
}) async {
  final preferred = actions.indexWhere((action) => action.preferred);
  final Object? reply;
  try {
    reply = await _channel.invokeMethod<Object?>('presentAlert', {
      'title': title,
      'message': message,
      'actions': [
        for (final action in actions)
          {'label': action.label, 'role': action.role.name},
      ],
      'preferred': preferred < 0 ? null : preferred,
      'dark': dark,
      'tint': tint.toARGB32(),
    });
  } on Exception catch (error, stack) {
    cloudyReport(
      error,
      stack,
      "while presenting Apple's alert; it resolves to null",
    );
    return null;
  }
  if (reply == null) return null;
  if (reply case final int index when index >= 0 && index < actions.length) {
    return actions[index].value;
  }
  cloudyReport(
    FormatException(
      'presentAlert replied ${cloudyRepr(reply)}, not the index of one of '
      'its ${actions.length} actions',
    ),
    StackTrace.current,
    "while reading the action picked in Apple's alert; it resolves to null",
  );
  return null;
}

/// The drawn alert: a [CloudyModal] with the title as its head, the message
/// as its body and the actions as buttons by role, the cancel one leading a
/// row and ending a stack. Escape runs as back does, which the route
/// [showCloudyAlert] pushes answers with the cancel action, or nothing
/// without one. Internal; [showCloudyAlert] shows it.
class CloudyAlertPanel<T> extends StatelessWidget {
  /// Constructs the panel.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAlertPanel({
    required this.title,
    required this.message,
    required this.actions,
    super.key,
  });

  /// The question, as the modal's head.
  final String title;

  /// The detail under it, as the modal's body.
  final String? message;

  /// The answers, as buttons in this order but the cancel one's.
  final List<CloudyAlertAction<T>> actions;

  static bool _notCancel(CloudyAlertAction<Object?> action) =>
      action.role != CloudyAlertRole.cancel;

  static CloudyButtonVariant _variant(CloudyAlertAction<Object?> action) =>
      switch (action.role) {
        CloudyAlertRole.cancel => CloudyButtonVariant.secondary,
        CloudyAlertRole.destructive => CloudyButtonVariant.danger,
        CloudyAlertRole.normal when action.preferred =>
          CloudyButtonVariant.fill,
        CloudyAlertRole.normal => CloudyButtonVariant.primary,
      };

  @override
  Widget build(BuildContext context) {
    final cancel = actions
        .where((action) => action.role == CloudyAlertRole.cancel)
        .firstOrNull;
    final message = this.message;
    return Actions(
      // Escape runs as back does; the route's own Escape is the scrim's.
      actions: {
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) => Navigator.maybePop(context),
        ),
      },
      // Holds focus inside the alert, so Escape reaches the action above
      // before the first Tab.
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        includeSemantics: false,
        child: CloudyModal.alert(
          head: Text(title),
          body: message == null ? null : Text(message),
          cancelLeads: cancel != null,
          actions: [
            for (final action in [?cancel, ...actions.where(_notCancel)])
              CloudyButton.wrapping(
                label: action.label,
                variant: _variant(action),
                onPressed: () => Navigator.pop(context, action.value),
              ),
          ],
        ),
      ),
    );
  }
}
