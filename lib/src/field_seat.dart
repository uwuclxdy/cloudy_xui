// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How a field and the box of words in it become one thing: the box takes the
// field's label and its note into itself. Internal: field.dart hands them down,
// and whatever builds on field_box.dart asks for them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The boxes under one field. The only one there is shows what the field says;
/// with none or several the field shows it round them.
class CloudyFieldSeat extends ChangeNotifier {
  final Set<State> _boxes = Set.identity();

  // What was answered since everybody last agreed. The boxes come while the
  // field is being built, so an answer that no longer holds is told after the
  // frame.
  final Set<bool> _answers = {};
  bool _soon = false;
  bool _gone = false;

  /// Whether one box shows it.
  bool get taken {
    final taken = _boxes.length == 1;
    _answers.add(taken);
    return taken;
  }

  void _put(State box, {required bool there}) {
    final changed = there ? _boxes.add(box) : _boxes.remove(box);
    if (!changed || _answers.isEmpty || _soon) return;
    _soon = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _soon = false;
      final taken = _boxes.length == 1;
      final wrong = _answers.contains(!taken);
      _answers
        ..clear()
        ..add(taken);
      if (wrong && !_gone) notifyListeners();
    });
  }

  /// Takes [box] out. Called from `deactivate`.
  void leave(State box) => _put(box, there: false);

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// What the field round a box says.
class CloudyFieldSay extends InheritedNotifier<CloudyFieldSeat> {
  /// Hands [label] and [note] to the boxes in [child].
  const CloudyFieldSay({
    required CloudyFieldSeat seat,
    required this.label,
    required this.note,
    required this.wrong,
    required super.child,
    super.key,
  }) : super(notifier: seat);

  /// What the box is for.
  final Widget? label;

  /// The line under its words, which takes no room while it is empty.
  final Widget note;

  /// Whether the field says that something is wrong.
  final bool wrong;

  /// Who shows it.
  CloudyFieldSeat get seat => notifier!;

  /// The seat of the field above [context], for a box to leave; null where
  /// there is no field.
  static CloudyFieldSeat? seatOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyFieldSay>()?.seat;

  /// What [box] has to show for the field above [context]; null where there is
  /// no field, where the field shows it itself, or while [box] does not
  /// [takes] it.
  static CloudyFieldSay? into(
    BuildContext context,
    State box, {
    bool takes = true,
  }) {
    final say = context.dependOnInheritedWidgetOfExactType<CloudyFieldSay>();
    if (say == null) return null;
    say.seat._put(box, there: takes);
    return takes && say.seat.taken ? say : null;
  }

  @override
  bool updateShouldNotify(CloudyFieldSay oldWidget) =>
      super.updateShouldNotify(oldWidget) ||
      label != oldWidget.label ||
      note != oldWidget.note ||
      wrong != oldWidget.wrong;
}
