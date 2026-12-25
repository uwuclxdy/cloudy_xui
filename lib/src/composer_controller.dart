// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyComposerController: the app's handle on a typing box. It owns the
// draft and the focus, so both outlive the box, and nothing here ever throws
// words away: they leave only through take(), and come back only into a box
// that holds none.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The typing box a controller drives. Internal: the box's state.
abstract interface class CloudyComposerHost {
  /// Whether the box holds something besides its words that a refused message
  /// must not mix with: files, or somebody speaking.
  bool get occupied;

  /// The words leave as the message [id].
  void leaving(Object id, String words);

  /// The words of the message [id] come back.
  void returning(Object id, String words);
}

/// The app's handle on a `CloudyComposer`: the draft, the focus, and the list
/// the box can grow into.
///
/// Keep one per chat and the draft is still there when the person comes back
/// to it. Whoever makes one disposes it. It tells its listeners when the box
/// opens or closes and when its list comes or goes; the words tell theirs
/// through [text].
///
/// ```dart
/// void send() {
///   final message = store.add(box.take(id: nextId), id: nextId);
///   setState(() {});
/// }
/// ```
class CloudyComposerController extends ChangeNotifier {
  /// A box holding [text].
  CloudyComposerController({String text = ''})
    : text = TextEditingController(text: text) {
    focus.addListener(_focused);
  }

  /// The words in the box.
  final TextEditingController text;

  /// The focus of its field.
  final FocusNode focus = FocusNode(debugLabel: 'CloudyComposer');

  CloudyComposerHost? _host;

  /// The box joins. Internal.
  void join(CloudyComposerHost host) {
    assert(
      _host == null || identical(_host, host),
      'A CloudyComposerController drives one CloudyComposer at a time.',
    );
    _host = host;
  }

  /// The box leaves. Internal.
  void leave(CloudyComposerHost host) {
    if (!identical(_host, host)) return;
    _host = null;
    // A list belongs to the box it grew out of, the draft does not.
    _shelf = null;
    _shelfId = null;
  }

  bool _expanded = false;

  /// Whether the box stands open: while its field has the focus, and after
  /// [expand].
  bool get open => focus.hasFocus || _expanded;

  /// Whether there is anything but blanks in the box.
  bool get hasWords => text.text.trim().isNotEmpty;

  void _focused() {
    // The box follows the keyboard from here on.
    _expanded = false;
    notifyListeners();
  }

  /// Opens the box without a keyboard, to show what is in it.
  void expand() {
    if (open) return;
    _expanded = true;
    notifyListeners();
  }

  /// Closes the box to its one row, and the keyboard and the list with it.
  /// Everything in it stays.
  void close() {
    closeShelf();
    if (focus.hasFocus) return focus.unfocus();
    if (!_expanded) return;
    _expanded = false;
    notifyListeners();
  }

  /// Takes the words out of the box, without the blanks round them. With [id]
  /// they fly to the `CloudyFlightPlace` of that id, which may join the page in
  /// the same frame or a few later. The box stays open; [close] closes it.
  String take({Object? id}) {
    final words = text.text.trim();
    if (id != null) _host?.leaving(id, words);
    text.clear();
    return words;
  }

  /// Puts [words] back into the box, the message [id] having been refused, and
  /// answers whether it could. It never touches what the person has begun
  /// since: with other words in the box, files, or somebody speaking it answers
  /// false, and the app keeps the message where it is.
  ///
  /// Call it before the message leaves the page, with its [id], and it flies
  /// back into the box, which opens for it.
  bool giveBack(String words, {Object? id}) {
    if (hasWords || (_host?.occupied ?? false)) return false;
    if (id != null) _host?.returning(id, words);
    text.value = TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: words.length),
    );
    return true;
  }

  /// Writes [words] where the cursor is, parted by a blank from what stands
  /// beside them: what was dictated, a name out of a list. Selected words are
  /// replaced.
  void add(String words) {
    if (words.isEmpty) return;
    final value = text.value;
    final whole = value.text;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: whole.length);
    final start = math.min(at.start, whole.length);
    final end = math.min(at.end, whole.length);
    final blank = RegExp(r'\s');
    final before =
        start > 0 &&
            !blank.hasMatch(whole[start - 1]) &&
            !blank.hasMatch(words[0])
        ? ' '
        : '';
    final after = end < whole.length && !blank.hasMatch(whole[end]) ? ' ' : '';
    text.value = TextEditingValue(
      text: whole.replaceRange(start, end, '$before$words$after'),
      selection: TextSelection.collapsed(
        offset: start + before.length + words.length,
      ),
    );
  }

  WidgetBuilder? _shelf;
  Object? _shelfId;

  /// Builds the list the box shows now; null while it shows none.
  WidgetBuilder? get shelf => _shelf;

  /// The id [showShelf] was given; null with no list open.
  Object? get shelfId => _shelfId;

  /// Grows the box into a list: models, modes, folders, people. The box gives
  /// it its ground, its insets and its scroll; [builder] gives the rows, each a
  /// `CloudyBlockRow.pressable`. The keyboard stays as it is. A tap beside the
  /// box, a back and Escape close it, and so does the app with [closeShelf]
  /// once a row is picked.
  ///
  /// [id] tells one list from another: shown again under the same id it closes,
  /// so a tool can call this on every press.
  void showShelf(WidgetBuilder builder, {Object? id}) {
    if (_shelf != null && id != null && id == _shelfId) return closeShelf();
    _shelf = builder;
    _shelfId = id;
    notifyListeners();
  }

  /// Folds the list away.
  void closeShelf() {
    if (_shelf == null) return;
    _shelf = null;
    _shelfId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    text.dispose();
    focus
      ..removeListener(_focused)
      ..dispose();
    super.dispose();
  }
}
