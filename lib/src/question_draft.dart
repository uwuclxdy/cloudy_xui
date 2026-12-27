// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyQuestionDraft: what somebody has picked and typed and not sent yet.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/glide.dart' show cloudyOutOfBuild;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// What somebody has picked and typed into a `CloudyQuestionCard` and not sent
/// yet. The card keeps one of its own; an app that shows the same questions
/// again on another page, or takes the typed [words] elsewhere when somebody
/// else was faster, holds it and disposes it.
class CloudyQuestionDraft extends ChangeNotifier {
  final Map<Object, CloudyQuestionPart> _parts = {};
  int _page = 0;
  int? _review;
  bool _editing = false;
  bool _gone = false;

  // The ids of the questions that a card shows with it.
  List<Object>? _ask;

  /// The question that shows, from 0, or the last one during review. Once a
  /// card shows other questions with it, that is the first of them.
  int get page => _review ?? _page;
  set page(int value) => _show(value);

  /// Whether the answers are open for review.
  bool get reviewing => _review != null;

  void _show(int page, {int? review, bool editing = false}) {
    if (_page == page && _review == review && _editing == editing) return;
    _page = page;
    _review = review;
    _editing = editing;
    notifyListeners();
  }

  /// Whether nothing is picked and nothing is typed, a note included.
  bool get isEmpty => _parts.values.every((part) => part.isEmpty);

  /// Every word typed as an answer, one question under the other.
  String get words => [
    for (final part in _parts.values)
      if (part.words.text.trim() case final words when words.isNotEmpty) words,
  ].join('\n');

  /// The answers to [questions] as they stand, one each.
  List<CloudyAnswer> answers(List<CloudyQuestion> questions) => [
    for (final question in questions) part(question).answer(question),
  ];

  /// Starts from [answers] given to [questions] before, in place of what it
  /// holds.
  void take(List<CloudyQuestion> questions, List<CloudyAnswer> answers) {
    for (final question in questions) {
      final given = answers.where((a) => a.question == question.id).firstOrNull;
      final part = this.part(question);
      part.words.text = given?.words ?? '';
      part.note.text = given?.note ?? '';
      part.picked
        ..clear()
        ..addAll(given?.options ?? const []);
    }
    notifyListeners();
  }

  /// What belongs to [question]. Internal.
  CloudyQuestionPart part(CloudyQuestion question) => _parts.putIfAbsent(
    question.id,
    () => CloudyQuestionPart._(notifyListeners, several: question.several),
  );

  /// Forgets everything.
  void clear() {
    for (final part in _parts.values) {
      part._clear();
    }
    _page = 0;
    _review = null;
    _editing = false;
    notifyListeners();
  }

  // A card changes it as it is built, when nobody who listens may build.
  @override
  void notifyListeners() => cloudyOutOfBuild(() {
    if (!_gone) super.notifyListeners();
  });

  @override
  void dispose() {
    _gone = true;
    for (final part in _parts.values) {
      part._dispose();
    }
    _parts.clear();
    super.dispose();
  }
}

/// The card keeps the last question behind the review while it slides away.
/// Internal.
extension CloudyQuestionPages on CloudyQuestionDraft {
  /// Belongs to [questions] from now on. Another ask starts at its first one.
  void open(List<CloudyQuestion> questions) {
    final had = _ask;
    final ask = _ask = [for (final question in questions) question.id];
    if (had != null && !listEquals(had, ask)) _show(0);
  }

  /// Which question to draw, including on the way to the review.
  int get questionPage => _page;

  /// Whether the way on leads straight back to the review.
  bool get editing => _editing;

  /// Opens the answers without moving the question that is leaving.
  void review(int last) => _show(_page, review: last);

  /// Opens a question from its answer.
  void edit(int page) => _show(page, editing: true);

  /// Leaves one question unanswered.
  void skip(CloudyQuestion question) => part(question)._clear();
}

/// The draft of one question. Internal.
class CloudyQuestionPart {
  CloudyQuestionPart._(this._changed, {required this.several}) {
    words.addListener(_typed);
    note.addListener(_noted);
  }

  final VoidCallback _changed;

  /// Whether more than one option can be picked.
  final bool several;

  /// The answer in one's own words.
  final TextEditingController words = TextEditingController();

  /// The note beside the picked option.
  final TextEditingController note = TextEditingController();

  /// What is picked.
  final Set<Object> picked = {};

  bool _wrote = false;
  String _last = '';
  bool _keptNote = false;
  String _lastNote = '';

  /// Whether [words] hold anything.
  bool get wrote => _wrote;

  /// Whether [note] holds anything.
  bool get noted => _keptNote;

  /// Whether there is nothing in it.
  bool get isEmpty => picked.isEmpty && !_wrote && !noted;

  // A moved cursor is no change, and only the first word and the last one
  // taken away change what the card shows.
  void _typed() {
    if (words.text == _last) return;
    _last = words.text;
    final wrote = words.text.trim().isNotEmpty;
    // One answer: whoever writes one has let go of the option.
    final lets = wrote && !several && picked.isNotEmpty;
    if (lets) picked.clear();
    if (wrote == _wrote && !lets) return;
    _wrote = wrote;
    _changed();
  }

  // A note is typed words too: the card keeps it while it is away.
  void _noted() {
    if (note.text == _lastNote) return;
    _lastNote = note.text;
    final kept = note.text.trim().isNotEmpty;
    if (kept == _keptNote) return;
    _keptNote = kept;
    _changed();
  }

  /// Picks [option], or lets go of it where several can be picked.
  void pick(Object option) {
    if (!several) {
      picked
        ..clear()
        ..add(option);
    } else if (!picked.remove(option)) {
      picked.add(option);
    }
    _changed();
  }

  /// The answer as it stands.
  CloudyAnswer answer(CloudyQuestion question) => CloudyAnswer(
    question.id,
    options: [
      for (final option in question.options)
        if (picked.contains(option.id)) option.id,
    ],
    // An option picked after the words were written stands for the answer.
    words: several || picked.isEmpty ? words.text.trim() : '',
    note: question.note && picked.isNotEmpty ? note.text.trim() : '',
  );

  void _clear() {
    picked.clear();
    words.clear();
    note.clear();
  }

  void _dispose() {
    words.dispose();
    note.dispose();
  }
}
