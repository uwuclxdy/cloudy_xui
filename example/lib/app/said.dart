// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What stands in a chat with an agent, one after the other: plain values of the
// app, which know nothing of how they are drawn.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:flutter/foundation.dart';

/// One thing in a chat. It tells its own row when it changes, so a word that
/// comes builds one row and not the page.
sealed class Said extends ChangeNotifier {
  /// What it is, wherever the chat shows it.
  final Object id = Object();

  /// Changes it and says so.
  void change(VoidCallback how) {
    how();
    notifyListeners();
  }
}

/// What the person wrote.
class Asked extends Said {
  /// Says [text], with [files] over it.
  Asked(
    this.text, {
    this.files = const [],
    this.state = CloudyMessageState.sent,
  });

  /// The words.
  final String text;

  /// What came with them.
  final List<Upload> files;

  /// How far it has come.
  CloudyMessageState state;

  /// Why it was not taken.
  String? refusal;

  /// What had been said last when the agent took it, for one that had to wait:
  /// the chat needs it to stand in the same place when it is opened again.
  Object? heardAfter;
}

/// What the agent said, in the few marks of markdown the app knows.
class Told extends Said {
  /// Says [text]; [arrives] lets it come little by little.
  Told(this.text, {bool arrives = false}) : shown = arrives ? 0 : text.length;

  /// The whole of it; shorter once somebody stops it half way.
  String text;

  /// How many letters of it have come.
  int shown;

  /// Whether more is on its way.
  bool get arriving => shown < text.length;
}

/// What the agent did between two things it said, the requests for leave in it
/// included. Whatever it does goes in here until somebody says something.
class Did extends Said {
  /// The [steps] it took, first to last, and what it [asks] leave for then.
  Did(List<CloudyStep> steps, {Request? asks})
    : work = [for (final step in steps) Took(step), ?asks];

  /// What was done, and what waits to be.
  List<Work> work;

  /// The request that waits for the person; null for none.
  Request? get waiting => work
      .whereType<Request>()
      .where((request) => !request.state.settled)
      .firstOrNull;
}

/// One thing the agent does.
sealed class Work {}

/// A step that needs no leave.
class Took extends Work {
  /// Takes [step].
  Took(this.step);

  /// The step.
  final CloudyStep step;
}

/// A question to the person.
class Question extends Said {
  /// Asks [questions].
  Question(this.questions);

  /// What is asked.
  final List<CloudyQuestion> questions;

  /// Where it stands.
  CloudyAskState state = CloudyAskState.open;

  /// What came back.
  List<CloudyAnswer>? answers;
}

/// Leave to run [command], and once it is there, the command that runs. The
/// [Did] it stands in tells when it changes.
class Request extends Work {
  /// Asks for leave.
  Request({
    required this.purpose,
    required this.runs,
    required this.ran,
    required this.command,
    this.output = 'done',
    this.always,
    this.risk,
  });

  /// What it is, wherever the app shows it.
  final Object id = Object();

  /// What it is for.
  final String purpose;

  /// What it does while it runs, and what it did.
  final String runs;

  /// See [runs].
  final String ran;

  /// What the command wrote.
  final String output;

  /// How far it is once it was allowed.
  CloudyStepState step = CloudyStepState.running;

  /// The very thing that would run.
  final String command;

  /// What else the switch would allow; null for no switch.
  final String? always;

  /// What it can do.
  CloudyRisk? risk;

  /// Whether [risk] is still to come.
  bool judging = false;

  /// Where it stands.
  CloudyAskState state = CloudyAskState.open;

  /// Which answer it got.
  bool? allowed;
}

/// The work broke off.
class Broke extends Said {
  /// It broke off by [why].
  Broke(this.what, this.why);

  /// What did not happen.
  final String what;

  /// The cause.
  final String why;
}

/// Everything under it is new to the reader.
class Fresh extends Said {}
