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

/// Reports an unnamed field or select once per place, in debug builds only.
mixin CloudyNamed {
  bool _namedTold = false;

  /// Reports [what] has no name once, unless [named]; never in a release.
  void cloudyCheckName(String what, {required bool named}) {
    if (_namedTold) return;
    assert(() {
      if (named) return true;
      _namedTold = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            '$what has no name; give it label: ..., semanticLabel: ... or a '
            'CloudyField. A placeholder is no name.',
          ),
          stack: StackTrace.current,
          library: 'cloudy_xui',
        ),
      );
      return true;
    }(), 'checks the name in debug builds only');
  }
}

/// The boxes under one field. The only one there is shows what the field says;
/// with none or several the field shows it round them.
class CloudyFieldSeat extends ChangeNotifier {
  final Set<State> _boxes = Set.identity();
  final Set<State> _all = Set.identity();

  // What was answered since everybody last agreed. The boxes come while the
  // field is being built, so an answer that no longer holds is told after the
  // frame.
  final Set<bool> _answers = {};
  bool _soon = false;
  bool _gone = false;
  bool _carried = false;

  /// Whether one box shows it.
  bool get taken {
    final taken = _boxes.length == 1 && _all.length == 1;
    _answers.add(taken);
    return taken;
  }

  /// Whether more than one box answers to this field.
  bool get shared => _all.length > 1;

  /// Whether the box that takes the words says them in its own node.
  bool get carried => _carried && !shared;
  set carried(bool value) {
    if (_carried == value) return;
    _carried = value;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone) notifyListeners();
    });
  }

  /// The focus of the box that takes the words, for a finger on the note.
  FocusNode? focus;

  void _after() {
    if (_answers.isEmpty || _soon) return;
    _soon = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _soon = false;
      final taken = _boxes.length == 1 && _all.length == 1;
      final wrong = _answers.contains(!taken);
      _answers
        ..clear()
        ..add(taken);
      if (wrong && !_gone) notifyListeners();
    });
  }

  void _put(State box, {required bool there, bool seen = false}) {
    final changed = there ? _boxes.add(box) : _boxes.remove(box);
    final showed = seen && _all.add(box);
    if (changed || showed) _after();
  }

  /// Takes [box] out. Called from `deactivate`.
  void leave(State box) {
    final gone = _all.remove(box);
    final changed = _boxes.remove(box);
    if (gone || changed) _after();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// A field's words. Internal.
typedef CloudySay = ({
  String? label,
  String? hint,
  String? error,
  String? done,
  Widget? errorIcon,
});

/// What the field round a box says.
class CloudyFieldSay extends InheritedNotifier<CloudyFieldSeat> {
  /// Hands [words] to the boxes in [child].
  const CloudyFieldSay({
    required CloudyFieldSeat seat,
    required this.words,
    required super.child,
    super.key,
  }) : super(notifier: seat);

  /// What the field says.
  final CloudySay words;

  /// The field above [context], if there is one.
  static CloudyFieldSay? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyFieldSay>();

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
    say.seat._put(box, there: takes, seen: true);
    return takes && say.seat.taken ? say : null;
  }

  @override
  bool updateShouldNotify(CloudyFieldSay oldWidget) =>
      super.updateShouldNotify(oldWidget) || words != oldWidget.words;
}
