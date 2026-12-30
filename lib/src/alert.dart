// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudyAlert: a short question whose answers are buttons, resolving to
// the picked answer's value. On iOS 26+ (Liquid Glass, Reduce Transparency or
// not) it is Apple's own UIAlertController (`ios/.../NativeAlert.swift`): the
// call waits for the glass probe's answer, then sends the title, the message
// and the actions as data (`presentAlert` on the plugin's channel); the reply
// is the picked action's index. Everywhere else it is a dialog of ours
// (dialog_route.dart): the title, the message (none without one) and the
// answers. Two whose words fit stand in one row, the way back at its start;
// else each has a line of its own, the way back the lowest. What destroys wears
// a sign beside its tone, which a row too narrow for both leaves out; a long
// label wraps inside its button; where the screen is too low the words scroll,
// and then the answers. Dismissal is Apple's rule on every platform: no
// scrim tap; Escape and back run the cancel action; an alert with no cancel
// action stays up until a pick. It answers once: a second tap on it, or one
// that was meant for the row that opened it, does nothing.
import 'dart:math' as math;

import 'package:cloudy_xui/src/ask_parts.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/dialog_parts.dart';
import 'package:cloudy_xui/src/dialog_route.dart';
import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/panel_back.dart' show CloudyPanelBack;
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/tap_guard.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart' show cloudyToastHold;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What an alert's action does, which sets how it shows.
enum CloudyAlertRole {
  /// An answer: Apple's default style; ours a plain button, the preferred one
  /// filled.
  normal,

  /// Backs out: Apple's cancel style; ours the button at the start of a row of
  /// two, else the lowest. Escape and back run it.
  cancel,

  /// Destroys or deletes: Apple's destructive red; ours the stopped tone and
  /// the warning sign. Ours takes no tap until it has stood still for half a
  /// second, or one meant for the question before it could answer this one; the
  /// alert gives a little under a tap that comes too early.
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
    this.icon,
    this.work,
  });

  /// The button's label, sentence case.
  final String label;

  /// The drawing before [label]; null is none, or the warning sign on a
  /// destructive action. A row of two leaves it out when it has only room for
  /// the words. Apple's alert has no drawings.
  final CloudyIcons? icon;

  /// What has to be through before the alert closes; null closes it at the tap.
  ///
  /// While it runs the answer shows that it does, the others are off and
  /// nothing closes the alert. It gives null when it worked, or why it did not
  /// in one short sentence: the alert says that over its answers, and each can
  /// be picked again. Give it a time limit of its own. What it throws is
  /// reported as the app's error, and the alert opens again without a word.
  ///
  /// Apple's alert on iOS 26+ closes at the tap: it comes again, with the
  /// sentence as its message, when the work did not go through. A cancel action
  /// has none, because a back has to get out at once.
  final Future<String?> Function()? work;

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
/// Called while a part of the page is being pressed, the alert grows out of
/// that part and closes back into it: the row turns into the question and the
/// question back into the row. [from] names another one, or the same after a
/// wait: its id (`CloudyBlockRow.id`, `CloudyPressable.id`). With none in
/// sight it rises to the foot of the screen.
///
/// On iOS 26+ it is Apple's alert; everywhere else a dialog of the package's.
/// Two answers stand in one row, the cancel action at its start, as long as the
/// words of both fit on one line; else, and with three or more, each has a line
/// of its own. Escape and back run the cancel action, the one whose role is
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
  Object? from,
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
  assert(
    actions.every(
      (action) => action.role != CloudyAlertRole.cancel || action.work == null,
    ),
    'showCloudyAlert: a cancel action has no work, a back closes at once.',
  );
  assert(() {
    if (actions.any((action) => action.role == CloudyAlertRole.cancel)) {
      return true;
    }
    final wrong = actions.where(
      (action) => action.value == null || action.value == false,
    );
    if (wrong.isEmpty) return true;
    final place = StackTrace.current
        .toString()
        .split('\n')
        .firstWhere(
          (line) =>
              !line.contains('cloudy_xui/src/alert.dart') &&
              !line.contains('showCloudyAlert'),
          orElse: () => '',
        );
    if (!_reportedAlerts.add(place)) return true;
    final action = wrong.first;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'showCloudyAlert: the action "${action.label}" holds '
          '${action.value == null ? 'null' : 'false'}, and no action cancels, '
          'so a close without a pick cannot be told from that action. Give '
          'the alert an action with role: CloudyAlertRole.cancel, or give its '
          'actions values other than null and false',
        ),
        library: 'cloudy_xui',
      ),
    );
    return true;
  }(), 'checks an alert without a cancel action in debug only');
  return _show(
    context: context,
    title: title,
    // Apple's alert draws an empty message as none (iOS 27.0 simulator,
    // pixel-equal to nil) and whitespace as a blank line, so only empty
    // drops the body.
    message: message == '' ? null : message,
    actions: actions,
    from: from,
  );
}

final _reportedAlerts = <String>{};

Future<T?> _show<T>({
  required BuildContext context,
  required String title,
  required String? message,
  required List<CloudyAlertAction<T>> actions,
  required Object? from,
}) async {
  // Known only until the first wait.
  final pressed = CloudyOpener.firing;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    // An alert shown before the probe answered would draw ours on a device
    // with Liquid Glass.
    await cloudyGlassProbed();
    if (!context.mounted) return null;
    if (cloudyNativeApple()) {
      // Apple's alert covers the whole Flutter view and pushes no route, its
      // dimming UIKit's own: the toasts are out of sight until its reply.
      final toasts = cloudyToastHold(context);
      CloudyPanelBack.opened.value++;
      try {
        var says = message;
        while (true) {
          final picked = await _presentApple(
            title: title,
            message: says,
            actions: actions,
            dark: Theme.of(context).brightness == Brightness.dark,
            // The light theme's deeper sapphire in both themes, as the native
            // fill button: iOS 27 paints the tint as the preferred action's
            // fill under Apple's white title, which reads under 3:1 on the
            // dark theme's accent and accentText.
            tint: cloudyLatte.accentHover,
          );
          if (picked == null) return null;
          final (:worked, :why) = await _run(picked);
          if (worked) return picked.value;
          if (!context.mounted) return null;
          says = why ?? message;
        }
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
    from: from,
    pressed: pressed,
    barrierDismissible: false,
    backValue: cancel == null ? null : (value: cancel.value),
    builder: (context) =>
        CloudyAlertPanel<T>(title: title, message: message, actions: actions),
  );
}

const MethodChannel _channel = MethodChannel('cloudy_xui');

/// Runs the work of [action], if it has any.
Future<({bool worked, String? why})> _run(
  CloudyAlertAction<Object?> action,
) async {
  try {
    final why = await action.work?.call();
    return (worked: why == null, why: why);
  } on Object catch (error, stack) {
    cloudyReport(
      error,
      stack,
      'while an answer of an alert was at work; the alert stays open',
    );
    return (worked: false, why: null);
  }
}

/// Presents Apple's alert with the actions as data and resolves to the action
/// whose index native replies with.
Future<CloudyAlertAction<T>?> _presentApple<T>({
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
    return actions[index];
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

/// The drawn alert: the title, the message and the answers. Escape runs as back
/// does, which the route [showCloudyAlert] pushes answers with the cancel
/// action, or nothing without one. Internal; [showCloudyAlert] shows it.
class CloudyAlertPanel<T> extends StatefulWidget {
  /// Constructs the panel.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAlertPanel({
    required this.title,
    required this.message,
    required this.actions,
    super.key,
  });

  /// The question.
  final String title;

  /// The detail under it.
  final String? message;

  /// The answers, in this order but the cancel one's.
  final List<CloudyAlertAction<T>> actions;

  @override
  State<CloudyAlertPanel<T>> createState() => _CloudyAlertPanelState<T>();
}

class _CloudyAlertPanelState<T> extends State<CloudyAlertPanel<T>> {
  // The answer whose work runs.
  CloudyAlertAction<T>? _working;

  // Why the last one did not work, and what the line that says so still says
  // while it folds away.
  String? _why;
  String _said = '';

  Future<void> _answer(CloudyAlertAction<T> action) async {
    final route = ModalRoute.of(context);
    // Answered already: a second pop would take the page.
    if (_working != null || !(route?.isCurrent ?? true)) return;
    if (action.work == null) return Navigator.pop(context, action.value);
    final dialog = route is CloudyModalRoute ? route : null;
    dialog?.holds = true;
    setState(() => _working = action);
    final (:worked, :why) = await _run(action);
    dialog?.holds = false;
    if (!mounted) return;
    if (!worked) {
      return setState(() {
        _working = null;
        _why = why;
        _said = why ?? _said;
      });
    }
    final navigator = Navigator.of(context);
    if (route == null || route.isCurrent) {
      navigator.pop(action.value);
    } else {
      // Something the work opened still lies over it.
      navigator.removeRoute(route, action.value);
    }
  }

  static const CloudyButtonSize _size = CloudyButtonSize.lg;

  CloudyButtonVariant _variant(CloudyAlertAction<T> action) =>
      switch (action.role) {
        CloudyAlertRole.destructive => CloudyButtonVariant.danger,
        CloudyAlertRole.normal when action.preferred =>
          CloudyButtonVariant.fill,
        CloudyAlertRole.normal => CloudyButtonVariant.primary,
        // Beside what destroys the way back is the firm one; beside anything
        // else it steps back.
        CloudyAlertRole.cancel =>
          widget.actions.any((a) => a.role == CloudyAlertRole.destructive)
              ? CloudyButtonVariant.primary
              : CloudyButtonVariant.secondary,
      };

  CloudyIcons? _icon(CloudyAlertAction<T> action) =>
      action.icon ??
      (action.role == CloudyAlertRole.destructive ? CloudyIcons.warning : null);

  Widget _button(CloudyAlertAction<T> action, {required bool drawn}) {
    final button = CloudyButton.wrapping(
      label: action.label,
      size: _size,
      variant: _variant(action),
      icon: _icon(action),
      drawn: drawn,
      loading: identical(action, _working),
      onPressed: _working == null || identical(action, _working)
          ? () => _answer(action)
          : null,
    );
    if (action.role != CloudyAlertRole.destructive) return button;
    // The tap may be meant for the question that stood here before this one.
    return CloudyTapGuard.telling(
      onEarly: (early) {
        final route = ModalRoute.of(context);
        if (early && route is CloudyModalRoute) route.refuse();
      },
      child: button,
    );
  }

  Widget _answers(BuildContext context, BoxConstraints constraints) {
    final all = widget.actions;
    final cancel = all.where((a) => a.role == CloudyAlertRole.cancel);
    final actions = [...all.where((a) => !cancel.contains(a)), ...cancel];
    final width = constraints.maxWidth;
    List<double> widths({required bool drawn}) => [
      for (final action in actions)
        cloudyButtonWidth(
          context,
          action.label,
          size: _size,
          variant: _variant(action),
          icon: drawn && _icon(action) != null,
        ),
    ];
    final least = widths(drawn: true);
    List<double>? row(List<double> least) {
      if (least.length != 2) return null;
      final room = width - CloudySpace.nested;
      final [a, b] = least;
      if (a + b > room) return null;
      // As wide as each other, unless one needs more than that.
      final first = math.max(a, math.min(room / 2, room - b));
      return [first, room - first];
    }

    // A drawing gives its room to the words before they go under each other.
    final bare = widths(drawn: false);
    final drawnRow = row(least);
    final inRow = drawnRow ?? row(bare);
    final drawn = drawnRow != null || inRow == null;
    return CloudyAlertAnswers(
      width: width,
      least: drawn ? least : bare,
      row: inRow,
      lowestLeads: cancel.isNotEmpty,
      children: [for (final action in actions) _button(action, drawn: drawn)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyAlertPanel(:title, :message) = widget;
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
        child: CloudyDialogRoom(
          words: CloudyScrollFade(
            axis: Axis.vertical,
            child: SingleChildScrollView(
              key: const ValueKey('cloudyModalText'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CloudyDialogHead(child: Text(title)),
                  if (message != null)
                    Padding(
                      key: const ValueKey('cloudyModalBody'),
                      padding: const EdgeInsets.fromLTRB(
                        CloudySpace.inset,
                        CloudySpace.nested,
                        CloudySpace.inset,
                        0,
                      ),
                      child: CloudyDialogWords.body(
                        child: Text(
                          message,
                          style: CloudyType.reading.copyWith(color: p.text2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          answers: SingleChildScrollView(
            key: const ValueKey('cloudyModalActions'),
            // The words alone keep the route's primary controller, which
            // PageDown scrolls with focus outside both: a second position on it
            // fails a ScrollAction from there.
            primary: false,
            padding: const EdgeInsets.all(CloudySpace.nested),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Beside the answer it belongs to, in sight whatever scrolls.
                CloudyFold(
                  open: _why != null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CloudySpace.nested,
                      CloudySpace.nested,
                      CloudySpace.nested,
                      0,
                    ),
                    child: CloudyAskLine(
                      _said,
                      icon: CloudyAskSigns.warning,
                      color: p.dangerText,
                      loud: true,
                    ),
                  ),
                ),
                const SizedBox(height: CloudySpace.action),
                LayoutBuilder(builder: _answers),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
