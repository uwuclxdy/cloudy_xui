// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What an edit makes of a code of so many signs, typed, pasted, filled in by
// the phone or sent by an input method alike. Internal.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The number of signs in [text] before the UTF-16 [offset]; one that is split
/// by it counts.
int cloudySignsBefore(String text, int offset) {
  var signs = 0;
  var at = 0;
  for (final sign in text.characters) {
    if (at >= offset) break;
    at += sign.length;
    signs++;
  }
  return signs;
}

/// The UTF-16 offset of sign [number] of [text], or its end.
int cloudyOffsetOfSign(String text, int number) =>
    text.characters.take(number).fold(0, (at, sign) => at + sign.length);

/// An edit of a code as the field takes it, and whether it hands the whole code
/// on: the last sign that was missing is there, a whole code took the place of
/// another, or a refused one was put right.
typedef CloudyCodeEdit = ({TextEditingValue value, bool completes});

/// Takes the edit from [before] to [now] of a code of [length] signs.
///
/// What it brings goes through [normalize] sign by sign: one that is refused
/// refuses all of it, and one that is dropped leaves the rest. A code that
/// would get too long is refused, unless what was brought is a whole code by
/// itself, which takes the place of the one that stood there. What is brought
/// to a full code that was [refused] begins the next one.
CloudyCodeEdit cloudyCodeEdit(
  TextEditingValue before,
  TextEditingValue now, {
  required int length,
  required String? Function(String sign)? normalize,
  bool refused = false,
}) {
  if (before.text == now.text) return (value: now, completes: false);
  final none = (value: before, completes: false);
  final had = before.text.characters.toList();
  final has = now.text.characters.toList();
  final (:head, :tail) = _kept(before, had, has);
  final brought = <String>[];
  var asTyped = true;
  for (final sign in has.sublist(head, has.length - tail)) {
    final taken = normalize == null ? sign : normalize(sign);
    if (taken == null) return none;
    asTyped &= taken == sign;
    brought.addAll(taken.characters);
  }
  CloudyCodeEdit take(List<String> signs, {required int caret}) {
    final text = signs.join();
    return (
      value: TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(
          offset: cloudyOffsetOfSign(text, caret),
        ),
      ),
      completes:
          signs.length >= length &&
          text != before.text &&
          brought.isNotEmpty &&
          (had.length < length || brought.length == length || refused),
    );
  }

  final signs = [...had.take(head), ...brought, ...had.skip(had.length - tail)];
  // It may still shrink where the app has put in too much.
  if (signs.length > length && signs.length >= had.length) {
    final whole = brought.length == length;
    final next = refused && brought.isNotEmpty && brought.length < length;
    return whole || next ? take(brought, caret: brought.length) : none;
  }
  final edit = take(signs, caret: head + brought.length);
  // Kept as it came, it keeps what an input method is still composing.
  return asTyped ? (value: now, completes: edit.completes) : edit;
}

// How many signs at the start and at the end an edit left alone. What was
// selected it did not, even where the same signs stand there again.
({int head, int tail}) _kept(
  TextEditingValue before,
  List<String> had,
  List<String> has,
) {
  final TextEditingValue(:text, :selection) = before;
  final (from, to) = selection.isValid
      ? (
          cloudySignsBefore(text, selection.start),
          cloudySignsBefore(text, selection.end),
        )
      : (had.length, 0);
  final most = math.min(had.length, has.length);
  var head = 0;
  while (head < math.min(most, from) && had[head] == has[head]) {
    head++;
  }
  var tail = 0;
  while (tail < math.min(most - head, had.length - to) &&
      had[had.length - 1 - tail] == has[has.length - 1 - tail]) {
    tail++;
  }
  return (head: head, tail: tail);
}
