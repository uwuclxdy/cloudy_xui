// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a run of steps is told: plain values, the words it says itself, and the
// title it writes from them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_parts.dart' show CloudyAskSigns;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/icon.dart';
import 'package:flutter/widgets.dart';

/// How a step stands.
enum CloudyStepState {
  /// At work now.
  running,

  /// Done.
  done,

  /// Failed.
  failed,

  /// It was not allowed, so it did nothing. A step with a [CloudyStep.ask]
  /// comes to it by itself.
  denied,
}

/// What a step does. It gives the step its drawing and its part of the title.
enum CloudyStepKind {
  /// Changes a file, or writes a new one.
  change(CloudyIcons.edit),

  /// Runs a command.
  command(CloudyIcons.terminal),

  /// Reads a file or looks at a picture.
  read(CloudyIcons.file),

  /// Looks for something in files.
  search(CloudyIcons.search),

  /// Opens a page of the web, or searches it.
  web(CloudyIcons.globe),

  /// Lets another agent do it.
  helper(CloudyIcons.user),

  /// Uses a tool of any other sort.
  tool(CloudyIcons.grid),

  /// Thinks. No title counts it.
  thought(CloudyIcons.more);

  CloudyStepKind(this.icon);

  /// Its drawing.
  final CloudyIcons icon;
}

/// One thing that was done: a command, a file read, a change, a thought.
///
/// ```dart
/// CloudyStep(
///   id: call.id,
///   kind: CloudyStepKind.command,
///   words: 'Ran the tests',
///   state: call.state,
/// )
/// ```
@immutable
class CloudyStep {
  /// Constructs the step.
  const CloudyStep({
    required this.id,
    required this.kind,
    required this.words,
    this.state = CloudyStepState.done,
    this.ask,
    this.since,
    this.file,
    this.icon,
    this.note,
    this.added,
    this.removed,
    this.picture,
    this.details,
  });

  /// What tells it from every other step of its run, for as long as it lives.
  final Object id;

  /// What it does.
  final CloudyStepKind kind;

  /// What it does, or did once it is done: "Reading login.ts", "Read login.ts".
  final String words;

  /// How it stands. Before its [ask] is answered nobody sees it.
  final CloudyStepState state;

  /// The leave it needs first. Until the answer is through the step is a card
  /// at the lower end of its run. Allowed, the card folds away and the step
  /// runs; denied, it turns into the step's row.
  final CloudyStepAsk? ask;

  /// When it began to run, for an app that knows: a run that was at work before
  /// its page was opened. Else it is counted from the moment it is first shown.
  final DateTime? since;

  /// The file it reads or changes: the title counts two steps on one file once.
  /// Without it two steps with the same [words] count as one file.
  final String? file;

  /// Another drawing than that of its [kind].
  final CloudyIcons? icon;

  /// What came of it, in a few words: "9 passed".
  final String? note;

  /// How many lines it added.
  final int? added;

  /// How many lines it removed.
  final int? removed;

  /// A small picture at its row's end, cropped to a square.
  final Widget? picture;

  /// Builds all it holds: a command and its output, a `CloudyDiffView`, a
  /// picture, a text. Null makes a row that opens nothing.
  final WidgetBuilder? details;
}

/// What a line shows of a step. Internal.
extension CloudyStepDrawn on CloudyStep {
  /// Its words.
  String get drawnWords => cloudyDrawnWords(words);

  /// What came of it.
  String? get drawnNote => switch (note) {
    final note? => cloudyDrawnWords(note),
    null => null,
  };
}

/// The leave a [CloudyStep] needs before it runs. It says what a
/// `CloudyPermissionCard` says and guards Allow the same way.
///
/// ```dart
/// CloudyStep(
///   id: call.id,
///   kind: CloudyStepKind.command,
///   words: call.runs ? 'Putting the docs online' : 'Put the docs online',
///   state: call.state,
///   ask: CloudyStepAsk(
///     title: 'Run a command',
///     body: CloudyExactText(call.command),
///     state: call.askState,
///     allowed: call.allowed,
///     onAllow: ({required always}) => answer(call, allowed: true),
///     onDeny: () => answer(call, allowed: false),
///   ),
/// )
/// ```
@immutable
class CloudyStepAsk {
  /// Constructs the request.
  const CloudyStepAsk({
    required this.title,
    required this.onAllow,
    required this.onDeny,
    this.purpose,
    this.meta = const [],
    this.body,
    this.risk,
    this.judging = false,
    this.always,
    this.state = CloudyAskState.open,
    this.allowed,
    this.reason,
    this.readOnly = false,
  });

  /// Who wants what.
  final String title;

  /// What it is for.
  final String? purpose;

  /// Short facts beside it: a time limit, a server's name.
  final List<String> meta;

  /// The thing itself, whole: a `CloudyExactText`, a change, fields.
  final Widget? body;

  /// What it can do, null while nobody has judged it. It can come at any time.
  final CloudyRisk? risk;

  /// Whether a judgement of it is still to come. Until this is false again
  /// nobody can allow it, whatever [risk] says by then; Deny works all the
  /// while.
  ///
  /// Hand in the [risk] and take this back in one build. When the judge fails,
  /// takes too long or has nothing to say, take it back without one: the step
  /// waits for as long as this is true, and Allow stays shut.
  final bool judging;

  /// What else the switch over the buttons would allow from now on, as
  /// `npm test ...`; null for no switch. There is none under a risk that
  /// cannot be undone.
  final String? always;

  /// Where the request stands.
  final CloudyAskState state;

  /// Which answer it got; null while there is none, or when nobody knows. While
  /// one is being sent the card remembers its own.
  final bool? allowed;

  /// Why the answer was refused.
  final String? reason;

  /// Whether the reader may only look: no buttons.
  final bool readOnly;

  /// Runs on an Allow that goes through, once per answer.
  final void Function({required bool always}) onAllow;

  /// Runs on Deny.
  final VoidCallback onDeny;
}

/// The words the steps say by themselves. An app in another language gives its
/// own.
@immutable
class CloudyStepsWords {
  /// Constructs the words.
  const CloudyStepsWords({
    this.changed = _changed,
    this.ran = _ran,
    this.read = _read,
    this.searched = _searched,
    this.used = _used,
    this.title = _title,
    this.more = _more,
    this.allSteps = _allSteps,
    // PLACEHOLDER(copy)
    this.whole = 'Show all',
    this.failures = _failures,
    this.denied = _denied,
    this.place = _place,
    // PLACEHOLDER(copy)
    this.back = 'Back',
    // PLACEHOLDER(copy)
    this.running = 'running',
    // PLACEHOLDER(copy)
    this.failed = 'failed',
    this.added = _added,
    this.removed = _removed,
    this.ask = const CloudyAskWords(),
  });

  /// A part of the title: how many files were changed.
  final String Function(int files) changed;

  /// A part of the title: how many commands were run.
  final String Function(int commands) ran;

  /// A part of the title: how many files were read.
  final String Function(int files) read;

  /// A part of the title: how many searches there were.
  final String Function(int searches) searched;

  /// A part of the title: how many other tools were used.
  final String Function(int tools) used;

  /// The title of a run, from one or two of the parts above.
  final String Function(List<String> parts) title;

  /// How many others are at work beside the step on the line, for a screen
  /// reader: the line shows `+2`.
  final String Function(int steps) more;

  /// The row that opens the whole run, from how many steps it has.
  final String Function(int count) allSteps;

  /// The row under the first lines of something longer.
  final String whole;

  /// How many steps failed, for a screen reader: also the button that leads
  /// from one to the next, which shows their number.
  final String Function(int count) failures;

  /// How many steps were denied, for a screen reader.
  final String Function(int count) denied;

  /// Which step of how many a page shows.
  final String Function(int at, int count) place;

  /// The arrow back to the list, for a screen reader.
  final String back;

  /// A step at work, for a screen reader.
  final String running;

  /// A failed step, for a screen reader.
  final String failed;

  /// How many lines were added, for a screen reader.
  final String Function(int count) added;

  /// How many lines were removed, for a screen reader.
  final String Function(int count) removed;

  /// What a request in the run says itself, and the row it leaves.
  final CloudyAskWords ask;

  // PLACEHOLDER(copy)
  static String _changed(int files) =>
      files == 1 ? 'edited a file' : 'edited $files files';
  // PLACEHOLDER(copy)
  static String _ran(int commands) =>
      commands == 1 ? 'ran a command' : 'ran $commands commands';
  // PLACEHOLDER(copy)
  static String _read(int files) =>
      files == 1 ? 'read a file' : 'read $files files';
  // PLACEHOLDER(copy)
  static String _searched(int searches) =>
      searches == 1 ? 'searched once' : 'searched $searches times';
  // PLACEHOLDER(copy)
  static String _used(int tools) =>
      tools == 1 ? 'used a tool' : 'used $tools tools';
  static String _title(List<String> parts) {
    final all = parts.join(', ');
    return '${all.substring(0, 1).toUpperCase()}${all.substring(1)}';
  }

  // PLACEHOLDER(copy)
  static String _more(int steps) => 'and $steps more';
  // PLACEHOLDER(copy)
  static String _allSteps(int count) => 'All $count steps';
  // PLACEHOLDER(copy)
  static String _failures(int count) => '$count failed';
  // PLACEHOLDER(copy)
  static String _denied(int count) => '$count denied';
  // PLACEHOLDER(copy)
  static String _place(int at, int count) => '$at of $count';
  // PLACEHOLDER(copy)
  static String _added(int count) => '$count added';
  // PLACEHOLDER(copy)
  static String _removed(int count) => '$count removed';

  /// The title of [steps]: what was changed first, then what was run, read and
  /// searched, two of these at the most. Only what was done counts. Null where
  /// that is nothing a title could count.
  String? titleOf(Iterable<CloudyStep> steps) {
    final parts = _parts([
      for (final step in steps)
        if (!cloudyStepWaits(step)) cloudyStepAnswered(step, ask),
    ], this);
    return parts.isEmpty ? null : title([...parts.take(2)]);
  }

  /// All a row says of [step].
  String describe(CloudyStep step) => [
    step.words,
    ...switch (step) {
      // Where it was denied says that it was.
      CloudyAnsweredStep(:final told?, state: CloudyStepState.denied) => [told],
      CloudyAnsweredStep(:final told, :final note) => [?note, ?told],
      _ => [?step.note],
    },
    if (step.added case final lines?) added(lines),
    if (step.removed case final lines?) removed(lines),
    if (step.state == CloudyStepState.running) running,
    if (step.state == CloudyStepState.failed) failed,
  ].join(', ');
}

/// [words] of something at work as they are drawn: with three dots at their
/// end, which nobody speaks. Internal.
String cloudyGoesOn(String words) => '${cloudyWithoutDots(words)}…';

/// [words] without the dots an app may have set at their end. Internal.
String cloudyWithoutDots(String words) =>
    words.replaceFirst(RegExp(r'[\s.…]+$'), '');

/// Whether an ask at [state] still stands as a card in its run: until the one
/// who asked has the answer. Internal.
bool cloudyAskStands(CloudyAskState state) => switch (state) {
  CloudyAskState.open ||
  CloudyAskState.sending ||
  CloudyAskState.slow ||
  CloudyAskState.refused => true,
  CloudyAskState.answered ||
  CloudyAskState.elsewhere ||
  CloudyAskState.expired => false,
};

/// Whether [step] is still a card. Internal.
bool cloudyStepWaits(CloudyStep step) => switch (step.ask) {
  final ask? => cloudyAskStands(ask.state),
  null => false,
};

/// Whether an ask at [state] was refused by a person, here or somewhere else.
/// Internal.
// The answer is read by position at its two call sites.
// ignore: avoid_positional_boolean_parameters
bool cloudyAskDenied(CloudyAskState state, bool? allowed) => switch (state) {
  CloudyAskState.answered || CloudyAskState.elsewhere => allowed == false,
  _ => false,
};

/// The drawing that says what became of an ask at [state], and what a screen
/// reader hears for it; null where there is nothing to say. Internal.
(CloudyIcons, String)? cloudyAskSign(
  CloudyAskState state,
  CloudyAskWords words, {
  required bool? allowed,
}) => switch (state) {
  CloudyAskState.slow => (CloudyAskSigns.late, words.slow),
  CloudyAskState.elsewhere => (
    CloudyAskSigns.elsewhere,
    switch (allowed) {
      true => words.allowedElsewhere,
      false => words.deniedElsewhere,
      null => words.answeredElsewhere,
    },
  ),
  CloudyAskState.expired => (CloudyAskSigns.late, words.expired),
  _ => null,
};

/// A step whose request is over, as its row shows it. Internal.
class CloudyAnsweredStep extends CloudyStep {
  /// Constructs the step.
  const CloudyAnsweredStep({
    required super.id,
    required super.kind,
    required super.words,
    required super.state,
    super.file,
    super.icon,
    super.note,
    super.added,
    super.removed,
    super.picture,
    super.details,
    this.sign,
    this.told,
  });

  /// A drawing at its row's end that says where it was answered.
  final CloudyIcons? sign;

  /// What a screen reader hears for the drawings that say what became of the
  /// request.
  final String? told;
}

/// [step] as its row shows it once its request is over: what became of that is
/// its state and its drawings. [gave] is the answer given here, for as long as
/// the app has not said which one it took. Internal.
CloudyStep cloudyStepAnswered(
  CloudyStep step,
  CloudyAskWords words, {
  bool? gave,
}) {
  final ask = step.ask;
  final denied = step.state == CloudyStepState.denied;
  if (step is CloudyAnsweredStep || ask == null && !denied) return step;
  final allowed = ask == null ? false : ask.allowed ?? gave;
  final at = ask?.state ?? CloudyAskState.answered;
  final late = at == CloudyAskState.expired;
  final did = !late && !cloudyAskDenied(at, allowed) && !denied;
  final sign = cloudyAskSign(at, words, allowed: ask?.allowed);
  return CloudyAnsweredStep(
    id: step.id,
    kind: step.kind,
    words: step.words,
    state: did ? step.state : CloudyStepState.denied,
    file: step.file,
    icon: did
        ? step.icon
        : late
        ? CloudyAskSigns.late
        : CloudyAskSigns.denied,
    note: did || late ? step.note : words.denied,
    added: did ? step.added : null,
    removed: did ? step.removed : null,
    picture: did ? step.picture : null,
    details: step.details,
    // One that ran out of time has the clock in the place of its kind.
    sign: late ? null : sign?.$1,
    told: sign?.$2,
  );
}

/// The parts of a run's title, the weightiest first. Only what was done counts;
/// two steps on one file are one.
List<String> _parts(Iterable<CloudyStep> steps, CloudyStepsWords words) {
  final done = [
    for (final step in steps)
      if (step.state == CloudyStepState.done) step,
  ];
  String? part(
    Set<CloudyStepKind> kinds,
    String Function(int count) say, {
    bool files = false,
  }) {
    final its = [
      for (final step in done)
        if (kinds.contains(step.kind)) step,
    ];
    if (its.isEmpty) return null;
    return say(
      files
          ? {for (final step in its) step.file ?? step.words}.length
          : its.length,
    );
  }

  return [
    ?part(const {CloudyStepKind.change}, words.changed, files: true),
    ?part(const {CloudyStepKind.command}, words.ran),
    ?part(const {CloudyStepKind.read}, words.read, files: true),
    ?part(const {CloudyStepKind.search}, words.searched),
    ?part(const {
      CloudyStepKind.web,
      CloudyStepKind.helper,
      CloudyStepKind.tool,
    }, words.used),
  ];
}
