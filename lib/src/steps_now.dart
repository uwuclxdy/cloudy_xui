// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What the parts of a chat and the line under it know of each other: a run says
// which step is at work and whether it waits for leave, the view what it finds
// among the rows, and the line says it to the reader. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The row of the chat round [context]; null outside one.
Element? cloudyChatRowOf(BuildContext context) {
  Element? row;
  context.visitAncestorElements((element) {
    if (element.widget is PageStorage) return false;
    if (element.widget.key is PageStorageKey<Object>) row = element;
    return true;
  });
  return row;
}

/// The id of [row].
Object? cloudyChatRowIdOf(Element? row) => switch (row?.widget.key) {
  PageStorageKey<Object>(:final value) => value,
  _ => null,
};

/// The step at work as the line says it.
@immutable
class CloudyStepNow {
  /// Constructs it.
  const CloudyStepNow({
    required this.id,
    required this.words,
    required this.since,
    required this.note,
    required this.label,
    required this.from,
    required this.onPressed,
  });

  /// Which step it is.
  final Object id;

  /// What it does.
  final String words;

  /// When it began.
  final DateTime since;

  /// What stands quietly behind that: how the step gets on, how many more are
  /// at work.
  final String? note;

  /// What a screen reader hears.
  final String label;

  /// What the page a press opens finds the line by.
  final Object from;

  /// Opens the step; null for one that has nothing to show yet.
  final VoidCallback? onPressed;

  @override
  bool operator ==(Object other) =>
      other is CloudyStepNow &&
      other.id == id &&
      other.words == words &&
      other.since == since &&
      other.note == note &&
      other.label == label &&
      other.from == from &&
      (other.onPressed == null) == (onPressed == null);

  @override
  int get hashCode => Object.hash(id, words, since, note, label, from);
}

/// What a chat says on its line by itself while no step is at work.
enum CloudyNowSays {
  /// A step waits for leave.
  leave,

  /// A question waits for its answer.
  answer,

  /// Several do.
  answers,

  /// An answer comes in.
  writes,
}

/// The step at work in one chat, what waits there for the person, and the line
/// that says it.
class CloudyStepsNow extends ChangeNotifier {
  final Map<Object, CloudyStepNow> _steps = {};
  final Set<Object> _asking = {};

  /// The eye of the cat on the line, which writes the answers in the chat.
  late final CloudyCaretEye eye = CloudyCaretEye()..onMoved = _say;

  /// The rows that have come into the chat in this frame: what an answer in
  /// one of them says is new, and in any other it was there before.
  Set<Object> fresh = const {};

  /// The empty room over the last row that was heard.
  double Function()? roomOver;

  /// Whether the chat is still on its way to where a place in a box can be
  /// seen: the eye waits for it.
  bool Function(RenderBox box, Rect place)? hides;

  /// Whether one row is another one or stands over it, both by their ids.
  bool Function(Object over, Object row)? isOver;

  /// Whether words are still being written in the row of [context] or over it.
  bool writesOver(BuildContext context) {
    final writer = eye.writer;
    if (writer == null) return false;
    final row = cloudyChatRowIdOf(cloudyChatRowOf(context));
    return row == null || (isOver?.call(writer.answer, row) ?? true);
  }

  /// The step at work that was told last; null while nothing works.
  CloudyStepNow? get step => _steps.values.lastOrNull;

  /// What the line says while there is no [step]; null for nothing.
  CloudyNowSays? get says => _asking.isNotEmpty ? CloudyNowSays.leave : _finds;

  /// The words for what the line [says].
  String Function(CloudyNowSays says)? wordsOf;

  /// [who], a run of steps, has [step] at work now, or nothing; [asks] when one
  /// of its steps waits for leave.
  void tell(Object who, CloudyStepNow? step, {bool asks = false}) {
    if (_steps[who] == step && _asking.contains(who) == asks) return;
    step == null ? _steps.remove(who) : _steps[who] = step;
    asks ? _asking.add(who) : _asking.remove(who);
    _say();
  }

  /// Runs when a part of the chat may have come to wait for the person, or to
  /// do so no more.
  VoidCallback? onChanged;

  /// What the view found among its rows.
  // A plain setter: nobody but the view writes it, and it tells the line.
  // ignore: avoid_setters_without_getters
  set finds(CloudyNowSays? finds) {
    if (finds == _finds) return;
    _finds = finds;
    _say();
  }

  CloudyNowSays? _finds;

  // The line stands beside the run in the tree, so it is built with the next
  // frame when the run is being built in this one.
  bool _saying = false;
  void _say() {
    // Words that go with the chat give the eye back.
    if (_over) return;
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return notifyListeners();
    }
    if (_saying) return;
    _saying = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _saying = false;
      if (!_over) notifyListeners();
    });
  }

  /// Since when the line has said the app's [words]; null for none, or while it
  /// says something else. It is known here also while the line is out of reach.
  DateTime? sinceOf(String? words) {
    if (words == _said) return _saidSince;
    _said = words;
    return _saidSince = words == null ? null : DateTime.now();
  }

  String? _said;
  DateTime? _saidSince;

  bool _over = false;

  @override
  void dispose() {
    _over = true;
    lined.dispose();
    super.dispose();
  }

  /// Whether some line says the step. A run shows one of its own where not.
  final ValueNotifier<bool> lined = ValueNotifier(false);

  int _lines = 0;

  /// A line has come that says the step.
  void join() => _lines++;

  /// It has left.
  void leave() => _lines--;

  /// Looks whether there is a line among what has just been built.
  void lookForLine() => lined.value = _lines > 0;
}

/// Hands the steps of one chat and its line the [now] they share.
class CloudyStepsNowScope extends InheritedWidget {
  /// Shares [now] in [child].
  const CloudyStepsNowScope({
    required this.now,
    required super.child,
    super.key,
  });

  /// What they share.
  final CloudyStepsNow now;

  /// What is shared at [context]; null outside a chat.
  static CloudyStepsNow? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyStepsNowScope>()?.now;

  @override
  bool updateShouldNotify(CloudyStepsNowScope oldWidget) =>
      !identical(now, oldWidget.now);
}

/// What stands under a chat. As long as it has not been built yet, it is taken
/// for a line that says the step; from then on it is looked at.
class CloudyBelowChat extends StatefulWidget {
  /// Watches [child].
  const CloudyBelowChat({required this.now, required this.child, super.key});

  /// What is shared in the chat.
  final CloudyStepsNow now;

  /// What stands there.
  final Widget child;

  @override
  State<CloudyBelowChat> createState() => _CloudyBelowChatState();
}

class _CloudyBelowChatState extends State<CloudyBelowChat> {
  void _look() => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.now.lookForLine();
  });

  @override
  void initState() {
    super.initState();
    _look();
  }

  @override
  void didUpdateWidget(CloudyBelowChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    _look();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
