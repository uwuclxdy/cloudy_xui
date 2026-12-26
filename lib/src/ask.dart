// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the question card and the permission card are told and tell back: plain
// values, and the few words the two say themselves.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where an ask stands: a question or a request for permission. The app says
/// it, the card only shows it.
enum CloudyAskState {
  /// It can be answered.
  open,

  /// An answer is on its way.
  sending,

  /// It has been on its way for longer than anybody expects.
  slow,

  /// The answer was taken.
  answered,

  /// It was not: the card opens again, the answer still picked.
  refused,

  /// Somebody answered it somewhere else.
  elsewhere,

  /// Its time ran out.
  expired;

  /// Whether the card has been answered as far as the reader sees.
  bool get settled => this != open && this != refused;
}

/// One thing that is asked.
@immutable
class CloudyQuestion {
  /// Asks [text].
  const CloudyQuestion(
    this.text, {
    this._id,
    this.options = const [],
    this.several = false,
    this.ownWords = true,
    this.note = false,
  });

  final Object? _id;

  /// What the answer names it by; [text] when none was given.
  Object get id => _id ?? text;

  /// The question itself.
  final String text;

  /// What can be picked.
  final List<CloudyQuestionOption> options;

  /// Whether more than one can be.
  final bool several;

  /// Whether an answer can be written instead.
  final bool ownWords;

  /// Whether an option with a preview takes a note beside it.
  final bool note;
}

/// One answer that can be picked.
@immutable
class CloudyQuestionOption {
  /// Offers [label].
  const CloudyQuestionOption(this.label, {this._id, this.note, this.preview});

  final Object? _id;

  /// What the answer names it by; [label] when none was given.
  Object get id => _id ?? label;

  /// Its words.
  final String label;

  /// What it means, in a line or two.
  final String? note;

  /// What it would look like: code, a change, a picture. It opens inside the
  /// option, with the button that picks it under it.
  final WidgetBuilder? preview;
}

/// What came back to one question.
@immutable
class CloudyAnswer {
  /// The answer to the question named [question].
  const CloudyAnswer(
    this.question, {
    this.options = const [],
    this.words = '',
    this.note = '',
  });

  /// The [CloudyQuestion.id].
  final Object question;

  /// The [CloudyQuestionOption.id]s picked, in the question's order.
  final List<Object> options;

  /// Words of one's own.
  final String words;

  /// The note beside the picked option.
  final String note;

  /// Whether the question was left without an answer.
  bool get skipped => options.isEmpty && words.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is CloudyAnswer &&
      other.question == question &&
      listEquals(other.options, options) &&
      other.words == words &&
      other.note == note;

  @override
  int get hashCode =>
      Object.hash(question, Object.hashAll(options), words, note);

  @override
  String toString() =>
      'CloudyAnswer($question, options: $options, words: "$words", '
      'note: "$note")';
}

/// What a command or a change can do, as far as somebody has judged it.
enum CloudyRiskLevel {
  /// Nothing is lost by it.
  safe,

  /// It changes something worth a look.
  caution,

  /// What it does cannot be undone.
  notUndone,
}

/// A judgement of what is about to run, with its reason.
@immutable
class CloudyRisk {
  /// Judges it as [level].
  const CloudyRisk(this.level, this.reason);

  /// How much is at stake.
  final CloudyRiskLevel level;

  /// Why, in one sentence.
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is CloudyRisk && other.level == level && other.reason == reason;

  @override
  int get hashCode => Object.hash(level, reason);
}

/// The words the two cards say themselves. An app in another language gives
/// its own.
@immutable
class CloudyAskWords {
  /// The words, each with an English default.
  const CloudyAskWords({
    // PLACEHOLDER(copy): every default below.
    this.allow = 'Allow',
    this.deny = 'Deny',
    this.always = 'Always allow',
    this.readOn = 'Show the rest',
    this.judging = 'Checking what it can do',
    this.safe = 'Safe',
    this.caution = 'Caution',
    this.notUndone = 'Cannot be undone',
    this.denied = 'Denied',
    this.allowedElsewhere = 'Allowed elsewhere',
    this.deniedElsewhere = 'Denied elsewhere',
    this.answeredElsewhere = 'Answered elsewhere',
    this.expired = 'Nobody answered in time.',
    this.sending = 'Sending',
    this.slow = 'No answer yet.',
    this.viewOnly = 'View only.',
    this.somethingElse = 'Something else',
    this.note = 'Note (optional)',
    this.pick = 'Pick this one',
    this.skip = 'Skip',
    this.skipped = 'Skipped',
    this.goOn = 'Next question',
    this.back = 'Previous question',
    this.review = 'Review', // PLACEHOLDER(copy)
    this.reviewTitle = 'Check your answers', // PLACEHOLDER(copy)
    this.send = 'Send',
    this.nothing = 'Pick an option or type an answer.',
    this.nothingAtAll = 'Answer at least one question.',
    this.change = 'Change the answer',
    this.place = _place,
    this.others = _others,
    this.fold = 'Fold',
  });

  /// The button that puts the request away without answering it.
  final String fold;

  /// Lets it run.
  final String allow;

  /// Refuses it.
  final String deny;

  /// The switch that lets this and all like it run from now on.
  final String always;

  /// The button in the place of [allow] while part of it was not in sight.
  final String readOn;

  /// While [allow] waits for a judgement, for a screen reader.
  final String judging;

  /// [CloudyRiskLevel.safe].
  final String safe;

  /// [CloudyRiskLevel.caution].
  final String caution;

  /// [CloudyRiskLevel.notUndone].
  final String notUndone;

  /// Under what was refused.
  final String denied;

  /// What was allowed somewhere else, for a screen reader.
  final String allowedElsewhere;

  /// What was refused somewhere else, for a screen reader.
  final String deniedElsewhere;

  /// What was answered somewhere else, for a screen reader.
  final String answeredElsewhere;

  /// What ran out of time, for a screen reader.
  final String expired;

  /// An answer on its way, for a screen reader: its look shows it.
  final String sending;

  /// An answer that takes long, for a screen reader.
  final String slow;

  /// In the place of the buttons for somebody who may only look.
  final String viewOnly;

  /// The row for words of one's own.
  final String somethingElse;

  /// The field for a note.
  final String note;

  /// Picks the option whose preview is open.
  final String pick;

  /// Leaves a question without an answer.
  final String skip;

  /// An unanswered question, on the review and for a screen reader.
  final String skipped;

  /// The way to the review, and its place in the card.
  final String review;

  /// The heading over the answers to check.
  final String reviewTitle;

  /// The way to the next question.
  final String goOn;

  /// The way back to the one before.
  final String back;

  /// Sends the answers.
  final String send;

  /// Over a question sent with nothing in it.
  final String nothing;

  /// Over several sent with nothing in any.
  final String nothingAtAll;

  /// What a tap on an answer does that can still be changed.
  final String change;

  /// Which question of how many.
  final String Function(int at, int of) place;

  /// How many more requests wait, for a screen reader.
  final String Function(int count) others;

  static String _place(int at, int of) => '$at of $of';

  // PLACEHOLDER(copy)
  static String _others(int count) =>
      count == 1 ? '1 more request' : '$count more requests';
}
